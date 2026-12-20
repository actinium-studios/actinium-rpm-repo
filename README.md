# GitHub Pages as a DNF/yum repository for rpm packages

## Add Actinium RPM Repo on a client

On each Fedora, RHEL, Rocky Linux, or AlmaLinux client, install the release
RPM. It adds `/etc/yum.repos.d/actinium-rpm.repo` for you; no repository
checkout is needed:

```bash
sudo dnf install https://rpm.actinium.top/repo/actinium-rpm-release-1.0-1.noarch.rpm
```

After it is installed, refresh DNF and install a package:

```bash
sudo dnf makecache --refresh --enablerepo=actinium-rpm
sudo dnf install PACKAGE_NAME
```

The release RPM is built and published by the repository's GitHub Actions
workflow. Its repository configuration uses
`https://rpm.actinium.top/repo/` and the public key at
`https://rpm.actinium.top/RPM-GPG-KEY`.

Because the repo uses `gpgcheck=1`, DNF may prompt to import its public key
when you install the first package. Verify the key before accepting. If you
prefer to import it manually:

```bash
wget -O RPM-GPG-KEY https://rpm.actinium.top/RPM-GPG-KEY
gpg --show-keys --with-fingerprint RPM-GPG-KEY
sudo rpm --import RPM-GPG-KEY
```

## Customize the site appearance

Edit [assets/site.css](assets/site.css) to change the homepage and package
listing styles. Push the change to `main`; the Pages workflow deploys the
updated stylesheet with the site.
