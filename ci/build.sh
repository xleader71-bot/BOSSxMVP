#!/usr/bin/env bash
# BOSS Signer builder: clones Feather (GPL-3.0) at a pinned commit,
# applies the BOSS Signer patch from sources/boss-signer/, builds unsigned IPA.
set -euo pipefail
ROOT="$PWD"
mkdir -p dist work
xcodebuild -version
if [ -d /Applications/Xcode_26.3.0.app ]; then
  sudo xcode-select -s /Applications/Xcode_26.3.0.app
  xcodebuild -version
fi

FEATHER_COMMIT=dcd33d8483120d6c59cf20add4993e9920c39226
rm -rf work/Feather
mkdir -p work/Feather
cd work/Feather
git init -q
git remote add origin https://github.com/claration/Feather.git
git fetch -q --depth 1 origin "$FEATHER_COMMIT"
git checkout -q FETCH_HEAD
git submodule update --init --recursive --depth 1
git log -1 --oneline

python3 "$ROOT/sources/boss-signer/patch.py" "$ROOT/sources/boss-signer"

echo "=== Building BOSS Signer (Feather fork, unsigned) ==="
make iphoneos

ls -lh packages/
cp packages/Feather.ipa "$ROOT/dist/BOSS-Signer-v2-unsigned.ipa"
cd "$ROOT"
ls -lh dist/
shasum -a 256 dist/*
