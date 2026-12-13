#!/usr/bin/env bash
# BOSSxMVP build 137 builder: decode WQ source, build default + hotd0g variants.
set -euo pipefail
ROOT="$PWD"
mkdir -p dist
xcodebuild -version || true
rm -rf wq-src wq.zip
base64 -D -i sources/WQFiles-0.9.61-keys.zip.b64 -o wq.zip 2>/dev/null || base64 --decode sources/WQFiles-0.9.61-keys.zip.b64 > wq.zip
mkdir -p wq-src
unzip -q wq.zip -d wq-src
SRC=$(find wq-src -maxdepth 2 -name build.sh | head -1 | xargs dirname)
echo "Source: $SRC"
cd "$SRC"
export WQ_SKIP_PREFLIGHT=1
WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-137-unsigned.ipa" bash ./build.sh
WQ_ENTITLEMENTS="$PWD/entitlements-hotd0g.plist" WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-137-hotd0g-unsigned.ipa" bash ./build.sh
ls -lh "$ROOT/dist"
