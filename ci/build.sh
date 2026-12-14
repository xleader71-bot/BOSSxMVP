#!/usr/bin/env bash
# BOSSxMVP build 140 JARVIS 2040 complete frontend reconstruction (WQ Files base)
set -euo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-src"; mkdir -p "$ROOT/dist" "$ROOT/build-src"
base64 -D -i "$ROOT/sources/WQFiles-0.9.61-keys.zip.b64" -o /tmp/wq140.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-keys.zip.b64" > /tmp/wq140.zip
cd "$ROOT/build-src" && unzip -q /tmp/wq140.zip && cd WQFiles-0.9.61
export WQ_SKIP_PREFLIGHT=1
WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-140-unsigned.ipa" bash ./build.sh
WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-140-hotd0g-unsigned.ipa" bash ./build.sh
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
