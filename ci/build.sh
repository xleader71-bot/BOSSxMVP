#!/usr/bin/env bash
# BOSSxMVP build 139 JARVIS 2040 HUD (WQ Files base)
set -euo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-src"; mkdir -p "$ROOT/dist" "$ROOT/build-src"
base64 -D -i "$ROOT/sources/WQFiles-0.9.61-keys.zip.b64" -o /tmp/wq139.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-keys.zip.b64" > /tmp/wq139.zip
cd "$ROOT/build-src" && unzip -q /tmp/wq139.zip && cd WQFiles-0.9.61
export WQ_SKIP_PREFLIGHT=1
WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-139-unsigned.ipa" bash ./build.sh
WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-139-hotd0g-unsigned.ipa" bash ./build.sh
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
