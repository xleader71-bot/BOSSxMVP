#!/usr/bin/env bash
# Generic IPA builder entry point, run by .github/workflows/build.yml.
# This file is a normal repo file, so it can be updated per app without
# editing the workflow itself.
set -euo pipefail
ROOT="$PWD"
mkdir -p dist work
xcodebuild -version

python3 - << 'PY'
import base64, pathlib
data = pathlib.Path("sources/WQFiles-0.9.61-glass.zip.b64").read_bytes()
pathlib.Path("work/source.zip").write_bytes(base64.b64decode(data))
PY
unzip -o -q work/source.zip -d work/src
cd work/src/WQFiles-0.9.61

echo "=== Building WQ Files 0.9.61 blue/black glass (default App Group entitlements) ==="
# Preflight skipped: WQScanInodeCheckpointTests hangs on GitHub macOS runners
# and times out after 900s (build 20); the other test suites passed.
WQ_SKIP_PREFLIGHT=1 bash ./build.sh
cp WQFiles.ipa "$ROOT/dist/BOSSxMVP-BlueBlackGlass-unsigned.ipa"

echo "=== Building WQ Files 0.9.61 blue/black glass (hotd0g: App Group + Siri entitlements) ==="
WQ_SKIP_PREFLIGHT=1 \
WQ_ENTITLEMENTS=entitlements-hotd0g.plist \
WQFILES_FINAL_IPA="$ROOT/dist/BOSSxMVP-BlueBlackGlass-hotd0g-unsigned.ipa" \
bash ./build.sh

cd "$ROOT"
ls -lh dist/
shasum -a 256 dist/*
