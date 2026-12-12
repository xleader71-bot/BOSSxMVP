#!/usr/bin/env bash
# BOSS AI Pro v2 builder (retry: run 36 compile ok, artifact upload failed): decodes sources/boss-ai.zip.b64, compiles SwiftUI app
# with swiftc (unsigned/ad-hoc), packages dist/BOSS-AI-Pro-unsigned.ipa.
# BOSS Signer sources remain in sources/boss-signer/ for restore.
set -euo pipefail
ROOT="$PWD"
mkdir -p dist
xcodebuild -version || true
rm -rf sources-boss-ai boss-ai.zip
base64 -D -i sources/boss-ai.zip.b64 -o boss-ai.zip 2>/dev/null || base64 --decode sources/boss-ai.zip.b64 > boss-ai.zip
mkdir -p sources-boss-ai
unzip -q boss-ai.zip -d sources-boss-ai
ls -R sources-boss-ai
bash sources-boss-ai/build-app.sh
