#!/usr/bin/env bash
# BOSSxMVP JARVIS137 uploaded-source build (separate from build 140)
set -euo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-src"; mkdir -p "$ROOT/dist" "$ROOT/build-src"
base64 -D -i "$ROOT/sources/WQFiles-0.9.61-jarvis137.zip.b64" -o /tmp/wqjarvis137.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-jarvis137.zip.b64" > /tmp/wqjarvis137.zip
cd "$ROOT/build-src" && unzip -q /tmp/wqjarvis137.zip && cd WQFiles-0.9.61
export WQ_SKIP_PREFLIGHT=1
WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-JARVIS137-unsigned.ipa" bash ./build.sh
WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-JARVIS137-hotd0g-unsigned.ipa" bash ./build.sh
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
# race B
# race C
# race D
