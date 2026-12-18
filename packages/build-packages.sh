#!/bin/sh
# build-packages.sh - build example .tar.gz packages (+ .sha256 sidecars)
# Usage: packages/build-packages.sh [output-dir]
# Default output: <repo>/build/packages/  (resolved relative to this script)
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OUT="${1:-$SCRIPT_DIR/../build/packages}"
mkdir -p "$OUT"
OUT=$(CDPATH= cd -- "$OUT" && pwd)

built=0
for pkgdir in "$SCRIPT_DIR"/*/; do
    [ -f "$pkgdir/manifest" ] || continue
    [ -d "$pkgdir/payload" ] || { echo "skip $pkgdir: no payload/" >&2; continue; }
    name=$(sed -n 's/^name=//p' "$pkgdir/manifest" | head -n1)
    version=$(sed -n 's/^version=//p' "$pkgdir/manifest" | head -n1)
    [ -n "$name" ] && [ -n "$version" ] || { echo "skip $pkgdir: manifest missing name/version" >&2; continue; }
    tarball="$OUT/$name-$version.tar.gz"
    # Tarball layout: ./manifest + ./payload/... (what pika-pkg expects)
    (cd "$pkgdir" && tar -czf "$tarball" manifest payload)
    (cd "$OUT" && sha256sum "$name-$version.tar.gz" > "$name-$version.tar.gz.sha256")
    echo "built $tarball"
    built=$((built+1))
done
[ "$built" -gt 0 ] || { echo "no packages found in $SCRIPT_DIR" >&2; exit 1; }
echo "$built package(s) in $OUT"
