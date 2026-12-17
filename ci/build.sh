#!/usr/bin/env bash
# BOSSxMVP 142 Liquid Glass black-screen fix
set -uo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build142"; mkdir -p "$ROOT/dist" "$ROOT/build142"
xcodebuild -version || true
cd "$ROOT/build142"
base64 -D -i "$ROOT/sources/WQFiles-0.9.61-142-liquid.zip.b64" -o b.zip || base64 -d "$ROOT/sources/WQFiles-0.9.61-142-liquid.zip.b64" > b.zip
unzip -q b.zip; cd WQFiles-0.9.61
WQ_SKIP_PREFLIGHT=1 WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-142-LiquidGlass-unsigned.ipa" bash build.sh
WQ_SKIP_PREFLIGHT=1 WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-142-LiquidGlass-hotd0g-unsigned.ipa" bash build.sh
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
# race 1797512685
