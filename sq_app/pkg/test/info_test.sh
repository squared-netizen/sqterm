#!/usr/bin/env bash
# sq_app/pkg/test/info_test.sh PKG: what `pkg info NAME` prints, for pkg
# built for this machine (sq_app/pkg/test/host.sh builds it and runs this).
# A made-up package, installed, and an index that names it: each line is a
# label in the first 12 columns and a plain value, the APK line says whether
# the APK carries it, and the archive line where its archive already is.
#
# Needs tar. Offline; works in a temporary folder it removes.
set -euo pipefail

PKG=$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0
check() { if "$@"; then echo "ok: ${what}"; else echo "FAIL: ${what}"; fails=$((fails + 1)); fi; }

export PREFIX=$work/app/usr
export PKG_DIR=$work/packages
mkdir -p "$PREFIX" "$PKG_DIR"
key=0123456789abcdef
sha=$(printf '0%.0s' $(seq 64))

# The package: one file, installed from a tarball.
tree=$work/tree
mkdir -p "$tree/SQ-INF" "$tree/share"
echo plain > "$tree/share/plain"
cat > "$tree/SQ-INF/manifest.json" <<JSON
{
  "format": "squared-cartridge",
  "format_version": 2,
  "kind": "package",
  "id": "infotest",
  "version": "1",
  "license": "MIT",
  "consumers": {
    "sqterm": {
      "key": "$key",
      "api": 28,
      "built_with": [],
      "files": ["share/plain"]
    }
  }
}
JSON
(cd "$tree" && tar --format=ustar --owner=0 --group=0 -cf "$work/infotest.tar" SQ-INF share)
"$PKG" install "$work/infotest.tar" > "$work/install.log" 2>&1 || { cat "$work/install.log"; exit 1; }

index() {  # BUNDLED: the index pkg last settled on, naming the package
  mkdir -p "$PREFIX/var/lib/sqterm"
  printf 'sqterm release index 2\ninfotest 1 %s %s %s -\n' "$key" "$1" "$sha" > "$PREFIX/var/lib/sqterm/release-index"
}
info() { "$PKG" info infotest > "$work/info.txt" 2>&1 || { cat "$work/info.txt"; exit 1; }; }
row() {  # LABEL: the value on LABEL's line
  local line
  while IFS= read -r line; do
    if [ "${line:0:12}" = "$(printf '%-12s' "$1")" ]; then printf '%s\n' "${line:13}"; return; fi
  done < "$work/info.txt"
  echo "(no $1 line)"
}
labels_fit() {  # every label within 12 columns, then one space, then the value
  local line
  while IFS= read -r line; do
    [ "${line:12:1}" = " " ] && [ "${line:13:1}" != " " ] && [ -n "${line:13}" ] || { echo "  $line"; return 1; }
  done < "$work/info.txt"
}

archive=$PREFIX/var/cache/sqterm/archive
asset=infotest-1-$key.tar.zst

index no
info
what="every label fits its column"
check labels_fit
what="the package is installed"
check [ "$(row installed | cut -d' ' -f1)" = 1 ]
what="a package the default APK leaves out"
check [ "$(row "in the APK")" = 'no (only the "all" APK carries it)' ]
what="an archive only in the repo"
check [ "$(row "its archive")" = "only in the repo (install downloads it)" ]

mkdir -p "$archive" && : > "$archive/$asset"
info
what="an archive in pkg's archive"
check [ "$(row "its archive")" = "in pkg's archive, and in the repo" ]

: > "$PKG_DIR/$asset"
info
what="an archive in two places"
check [ "$(row "its archive")" = "in pkg's archive and the packages folder, and in the repo" ]

index yes
info
what="a package the default APK carries"
check [ "$(row "in the APK")" = 'yes (the default and "all" APKs carry it)' ]
what="every label still fits its column"
check labels_fit

echo "$fails failed"
[ "$fails" -eq 0 ]
