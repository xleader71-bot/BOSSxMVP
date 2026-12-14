#!/usr/bin/env bash
# HAMZAxCHEATS build 137 main app (normal 137 source rebranded)
set -euo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-src"; mkdir -p "$ROOT/dist" "$ROOT/build-src"
base64 -D -i "$ROOT/sources/WQFiles-0.9.61-hamza137.zip.b64" -o /tmp/hamza137.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-hamza137.zip.b64" > /tmp/hamza137.zip
cd "$ROOT/build-src" && unzip -q /tmp/hamza137.zip && cd WQFiles-0.9.61
export WQ_SKIP_PREFLIGHT=1
WQFILES_FINAL_IPA="$ROOT/dist/HAMZAxCHEATS-137-unsigned.ipa" bash ./build.sh
WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/HAMZAxCHEATS-137-hotd0g-unsigned.ipa" bash ./build.sh
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*

# race hamza B
# race hamza C
# race hamza D
