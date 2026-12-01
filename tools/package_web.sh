#!/usr/bin/env bash
# Builds the web app and packs it for the daemon to embed: dlm-server's
# tools/fetch_web.sh downloads `dlm-web-<tag>.tar.gz` and its `.sha256` from the
# release of this repository, checks the checksum, and unpacks it into the binary.
#
#   tools/package_web.sh <version> [outdir]
#
# The archive holds the contents of the build at its top level (index.html,
# main.dart.js, canvaskit/, ...), plus the licence. SKIP_BUILD=1 packs an
# existing apps/dlm_app/build/web.
set -euo pipefail
version="${1:?version, for example 1.0.0}"
out="${2:-dist}"
tag="v${version#v}"
build_name="${version#v}"
build_name="${build_name%%-*}"
number="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
web="$PWD/apps/dlm_app/build/web"

if [ -z "${SKIP_BUILD:-}" ]; then
  # --no-web-resources-cdn: CanvasKit and the fonts are in the build, nothing is
  # fetched from a CDN. --pwa-strategy=none: no service worker, so a new daemon
  # (with a new web app inside it) is never hidden behind a cached old one.
  (cd apps/dlm_app && flutter build web -t lib/main_web.dart --release \
    --no-web-resources-cdn --pwa-strategy=none \
    --build-name "$build_name" --build-number "$number" \
    --dart-define="DLM_VERSION=${version#v}")
fi
test -f "$web/index.html" || { echo "no build in $web" >&2; exit 1; }

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -R "$web/." "$stage/"
cp LICENSE "$stage/LICENSE.txt"

# What this build never loads is left out, because the daemon embeds every file
# as it is: the CanvasKit variants of the WebAssembly renderer (skwasm, wimp)
# and the experimental paragraph one, and the debug symbol files. A browser
# loads canvaskit/chromium/* (Chrome, Edge) or canvaskit/canvaskit.* (Firefox,
# Safari).
rm -rf "$stage"/canvaskit/skwasm* "$stage"/canvaskit/wimp* "$stage/canvaskit/webparagraph"
find "$stage" -name '*.symbols' -delete
rm -f "$stage/.last_build_id"
test -f "$stage/canvaskit/canvaskit.wasm" && test -f "$stage/canvaskit/chromium/canvaskit.wasm" \
  || { echo "the build has no CanvasKit to pack" >&2; exit 1; }

archive="$out/dlm-web-$tag.tar.gz"
# Reproducible where GNU tar is available; on macOS the extended attributes
# and AppleDouble files are left out.
if tar --version 2>/dev/null | grep -q 'GNU tar'; then
  tar -C "$stage" --sort=name --mtime='@0' --owner=0 --group=0 --numeric-owner -czf "$archive" .
else
  COPYFILE_DISABLE=1 tar -C "$stage" -czf "$archive" .
fi

# The checksum file is "<hash>  <name>", which `sha256sum -c` reads as well.
if command -v sha256sum >/dev/null 2>&1; then
  (cd "$out" && sha256sum "dlm-web-$tag.tar.gz" > "dlm-web-$tag.tar.gz.sha256")
else
  (cd "$out" && shasum -a 256 "dlm-web-$tag.tar.gz" > "dlm-web-$tag.tar.gz.sha256")
fi
echo "$archive"
