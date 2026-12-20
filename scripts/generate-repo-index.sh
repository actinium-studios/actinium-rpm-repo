#!/usr/bin/env bash
# generate-repo-index.sh
#
# Purpose: Write simple HTML directory listings for a Pages-hosted DNF repo.
#   GitHub Pages has no autoindex; without index.html a browser 404s on dirs.
# Usage:   ./scripts/generate-repo-index.sh SITE_DIR
# Needs:   bash, find; SITE_DIR/repo/ must exist (RPMs optional).
# CI:      Yes. Called from publish-rpm-repo.yml after createrepo_c.
set -euo pipefail

SITE_DIR="${1:?usage: $0 SITE_DIR}"
REPO_DIR="$SITE_DIR/repo"
test -d "$REPO_DIR"

repo_url="https://rpm.actinium.top/repo/"
generated_at="$(date -u +'%Y-%m-%d %H:%M UTC')"

: > "$SITE_DIR/.nojekyll"
[[ -f "$REPO_DIR/manifest.txt" ]] || : > "$REPO_DIR/manifest.txt"
install -m 0644 "$(dirname "${BASH_SOURCE[0]}")/../assets/site.css" "$SITE_DIR/site.css"

write_repo_index() {
  {
    cat <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Actinium RPM Repository</title>
<link rel="stylesheet" href="../site.css">
</head>
<body>
<div class="page-shell">
<header class="hero">
  <span class="eyebrow">DNF / YUM repository</span>
  <h1>Actinium RPM</h1>
  <p>Packages for Fedora, RHEL, Rocky Linux, and AlmaLinux.</p>
  <p class="hero-meta">Generated ${generated_at}. Base URL: <code>${repo_url}</code></p>
</header>
<main class="content">
<section class="card">
<h2>Repository links</h2>
<p>
Use the base URL above in your DNF repository configuration.
</p>
<ul class="quick-links">
  <li><a href="manifest.txt"><code>manifest.txt</code></a></li>
  <li><a href="repodata/repomd.xml"><code>repodata/repomd.xml</code></a></li>
  <li><a href="../">Site root</a></li>
</ul>
</section>
<section class="card">
<h2>Packages</h2>
<div class="table-scroll">
<table>
<thead><tr><th>File</th><th class="size">Size</th></tr></thead>
<tbody>
HTML
    while IFS= read -r -d '' f; do
      base="$(basename "$f")"
      [[ "$base" == "index.html" ]] && continue
      size="$(wc -c < "$f" | tr -d ' ')"
      if command -v numfmt >/dev/null 2>&1; then
        hsize="$(numfmt --to=iec --suffix=B "$size")"
      else
        hsize="${size}B"
      fi
      printf '<tr><td><a href="%s"><code>%s</code></a></td><td class="size">%s</td></tr>\n' \
        "$base" "$base" "$hsize"
    done < <(find "$REPO_DIR" -maxdepth 1 -type f ! -name 'index.html' -print0 | sort -z)
    cat <<'HTML'
</tbody>
</table>
</div>
</section>
</main>
<footer>Actinium RPM &middot; Served securely over HTTPS</footer>
</div>
</body>
</html>
HTML
  } > "$REPO_DIR/index.html"
}

write_root_index() {
  cat > "$SITE_DIR/index.html" <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Actinium RPM</title>
<link rel="stylesheet" href="site.css">
</head>
<body>
<div class="page-shell">
<header class="hero">
  <span class="eyebrow">DNF / YUM repository</span>
  <h1>Actinium RPM</h1>
  <p>Browse and install RPM packages for Fedora, RHEL, Rocky Linux, and AlmaLinux.</p>
  <a class="button" href="repo/">Browse packages</a>
</header>
<main class="content">
<section class="card">
<h2>Repository information</h2>
<p>Configure DNF with <code>https://rpm.actinium.top/repo/</code>.</p>
<ul>
  <li><a href="repo/">Package repository (<code>repo/</code>)</a></li>
  <li><a href="repo/repodata/repomd.xml"><code>repodata/repomd.xml</code></a></li>
  <li><a href="RPM-GPG-KEY"><code>RPM-GPG-KEY</code></a> (when signed)</li>
</ul>
</section>
</main>
<footer>Actinium RPM &middot; Served securely over HTTPS</footer>
</div>
</body>
</html>
HTML
}

write_repo_index
write_root_index
echo "Wrote indexes under $SITE_DIR"
