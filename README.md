# GitHub Pages as a DNF/yum repository for rpm packages

A small template for publishing RPM packages over
[GitHub Pages](https://docs.github.com/en/pages) so `dnf` and `yum` can
install them like any other HTTP repo.

## Why GitHub Pages

A yum/DNF repository is mostly static files:

1. Package files (`.rpm`)
2. Metadata under `repodata/` (`repomd.xml` and friends from `createrepo_c`)
3. A base URL clients can reach over HTTPS
4. Optional OpenPGP public key for `gpgcheck=1`

GitHub Pages already serves static trees over HTTPS. You do not need Copr,
a VPS, or object storage for a personal or small-project package stream.

## One-time setup (required)

The Actions `GITHUB_TOKEN` can **deploy** to Pages. It often **cannot
create** the Pages site the first time (`Resource not accessible by
integration`). Do this once per repo before the workflow will succeed:

1. Repo **Settings → Pages → Build and deployment → Source: GitHub Actions**
2. Or from a machine with admin auth:

```bash
gh api -X POST "repos/OWNER/REPO/pages" \
  -f build_type=workflow \
  -f source[branch]=main \
  -f source[path]=/
```

3. If the first deploy waits on approval, allow the `github-pages`
   environment for your default branch
   (**Settings → Environments → github-pages**).

## Layout

```
.
├── .github/workflows/publish-rpm-repo.yml
├── scripts/generate-repo-index.sh
├── scripts/rpm-gpg-import.sh
├── scripts/sign-rpms.sh
├── packaging/gpg/               # public.asc + keyid when you sign
├── repo/                        # drop .rpm files here (or build them in CI)
├── example/my-project.repo      # unsigned client sample
├── example/my-project-signed.repo
└── README.md
```

After deploy, the public base URL looks like:

`https://<user>.github.io/<repo>/repo/`

When signed, the public key is also at:

`https://<user>.github.io/<repo>/RPM-GPG-KEY`

## Client `.repo` file

Unsigned personal stream:

```ini
[my-pages-rpms]
name=My project RPMs (GitHub Pages)
baseurl=https://USER.github.io/REPO/repo/
enabled=1
gpgcheck=0
```

Signed stream (preferred if anyone else installs the packages):

```ini
[my-pages-rpms]
name=My project RPMs (GitHub Pages)
baseurl=https://USER.github.io/REPO/repo/
enabled=1
gpgcheck=1
gpgkey=https://USER.github.io/REPO/RPM-GPG-KEY
```

`gpgcheck=0` is honest for an unsigned personal stream. If other people
should trust the packages, sign them and set `gpgcheck=1` with your key.

Copy [example/my-project.repo](example/my-project.repo) or
[example/my-project-signed.repo](example/my-project-signed.repo) and
replace `USER` / `REPO`.

## GPG signing and secrets

### Generate a key (once)

```bash
./scripts/rpm-gpg-import.sh --generate
# writes packaging/gpg/public.asc and packaging/gpg/keyid.txt
# private key stays only in the temporary GPG home unless you export it
```

Export and keep the private key offline (not in git):

```bash
# if you generated into a known GPG home:
gpg --homedir /path/to/home --armor --export-secret-keys KEYID > private.asc
chmod 600 private.asc
```

Commit only the public material under `packaging/gpg/`.

### Actions secrets

| Secret | Required | Contents |
| --- | --- | --- |
| `GPG_PRIVATE_KEY` | To sign in CI | Full armored private key |
| `GPG_PUBLIC_KEY` | Optional | Armored public key |
| `GPG_KEY_ID` | Optional | Short key id if several keys exist |

```bash
gh secret set GPG_PRIVATE_KEY -R OWNER/REPO < private.asc
gh secret set GPG_PUBLIC_KEY -R OWNER/REPO < packaging/gpg/public.asc
gh secret set GPG_KEY_ID -R OWNER/REPO -b "$(tr -d ' \n' < packaging/gpg/keyid.txt)"
gh secret list -R OWNER/REPO
```

GitHub shows **names only** after set. Values are write-only. If you lose
the private key, generate a new one, replace secrets, resign packages, and
republish Pages.

### Sign order

1. Stage `.rpm` files
2. `./scripts/sign-rpms.sh site/repo` (or `repo/`)
3. `createrepo_c`
4. Publish `RPM-GPG-KEY` on the site root

Sign **before** metadata. The workflow does this when `GPG_PRIVATE_KEY` is
set and at least one RPM is present (Fedora container for `rpmsign`).

Local path without Docker:

```bash
export GPG_PRIVATE_KEY_FILE=$PWD/private.asc
# needs rpm-sign + gnupg on the host
./scripts/sign-rpms.sh repo
createrepo_c repo
```

Details: [packaging/gpg/README.md](packaging/gpg/README.md).

### Rotate

1. New key + new `public.asc` / `keyid.txt`
2. Replace `GPG_*` secrets
3. Re-sign every RPM and redeploy Pages
4. Clients import the new public key (or refresh `gpgkey=`)

Do not flip clients to the new key until Pages serves packages signed with
it.

## What CI does

1. Copy `.rpm` files from `repo/` (add your own build step above that if needed).
2. If RPMs exist and `GPG_PRIVATE_KEY` is set: sign inside Fedora, write
   `site/RPM-GPG-KEY`.
3. Run `createrepo_c` on the staged tree.
4. Write `repo/manifest.txt` (optional but useful for humans).
5. Generate `index.html` pages. Pages has no autoindex; a bare directory
   URL is a browser 404 even when `dnf` works.
6. Touch `.nojekyll` so Pages never runs Jekyll on RPM paths.
7. Upload with `actions/upload-pages-artifact` and deploy with
   `actions/deploy-pages`.
8. Poll until `repodata/repomd.xml` returns HTTP 200.

See [`.github/workflows/publish-rpm-repo.yml`](.github/workflows/publish-rpm-repo.yml).

## HTML indexes

```bash
./scripts/generate-repo-index.sh site
```

`scripts/generate-repo-index.sh` writes listings for `/` and `/repo/` plus
links to `repodata/repomd.xml`, `manifest.txt`, and `RPM-GPG-KEY` when
present.

## Verify with dnf5

Staged tree before deploy:

```bash
# unsigned
sudo dnf5 install -y \
  --repofrompath=myrepo,file:///path/to/site/repo \
  --repo=myrepo \
  --setopt=myrepo.gpgcheck=0 \
  your-package-name

# signed (after rpm --import site/RPM-GPG-KEY)
sudo rpm --import /path/to/site/RPM-GPG-KEY
sudo dnf5 install -y \
  --repofrompath=myrepo,file:///path/to/site/repo \
  --repo=myrepo \
  --setopt=myrepo.gpgcheck=1 \
  --setopt=myrepo.gpgkey=file:///path/to/site/RPM-GPG-KEY \
  your-package-name
```

Live Pages URL after deploy:

```bash
curl -fsSL https://USER.github.io/REPO/repo/repodata/repomd.xml | head
curl -fsSL https://USER.github.io/REPO/RPM-GPG-KEY | head
sudo dnf5 install -y \
  --repofrompath=myrepo,https://USER.github.io/REPO/repo/ \
  --repo=myrepo \
  your-package-name
```

Check a package signature:

```bash
rpm --checksig path/to/package.rpm
```

## Tips

* **Enable Pages before the first deploy.** `configure-pages` with
  `enablement: true` still fails when the token cannot create the site.
  Set Source to GitHub Actions once (UI or `gh api`), then deploy.
* **`.nojekyll` is required** if any path looks like something Jekyll
  would skip or rewrite.
* **Ship `index.html` for humans.** Package managers do not need it; people
  clicking the Pages URL do.
* **Poll `repomd.xml` after deploy.** The deploy action can succeed before
  the CDN edge serves the new tree.
* **Do not cancel in-flight Pages deploys.** Queue the next run instead of
  tearing down a half-published repo.
* **Empty `repo/` is a valid smoke test.** `createrepo_c` still writes
  `repodata/`; you get a live metadata URL before the first real RPM.
* **Sign before `createrepo_c`.** Metadata should describe the signed bits
  you actually ship.
* **Publish the public key on Pages.** Clients need a stable `gpgkey=` URL
  or a file under `/etc/pki/rpm-gpg/`.
* **Secrets are write-only.** `gh secret list` shows names, not values.
  Keep an offline private key. Losing it means rotate, resign, republish.
* **Ubuntu `rpmsign` is flaky.** Prefer a Fedora (or RHEL-family) container
  for signing in CI.
* **Never commit the private key.** Commit `packaging/gpg/public.asc` only.

## Related

* Twin template for Flatpak ostree on Pages:
  [github-pages-flatpak-repo](https://github.com/sirredbeard/github-pages-flatpak-repo)
* [GitHub Pages](https://docs.github.com/en/pages) and
  [deploying Pages with Actions](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site#publishing-with-a-custom-github-actions-workflow)
* [Creating a repository](https://dnf.readthedocs.io/en/latest/cli_vs_dnf.html)
  with `createrepo_c`; RPM signing via `rpmsign` / `rpm --addsign`
