#!/usr/bin/env bash
# BOSS Keys Panel v2.0 Liquid Glass iOS IPA builder (no login). Retry after queue stall. Previous builders in git history.
set -euo pipefail
ROOT="$PWD"; SRC="$ROOT/sources/boss-keys-panel"
rm -rf "$ROOT/dist" "$ROOT/build"; mkdir -p "$ROOT/dist"
APP="$ROOT/build/Payload/BossKeys.app"; mkdir -p "$APP"
xcodebuild -version
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"; echo "SDK: $SDK"
base64 -D -i "$SRC/AppIcon1024.png.b64" -o /tmp/icon1024.png
base64 -D -i "$SRC/BossBanner.jpg.b64" -o "$APP/BossBanner.jpg"
sips -z 180 180 /tmp/icon1024.png --out "$APP/AppIcon60x60@3x.png" >/dev/null
sips -z 120 120 /tmp/icon1024.png --out "$APP/AppIcon60x60@2x.png" >/dev/null
sips -z 152 152 /tmp/icon1024.png --out "$APP/AppIcon76x76@2x.png" >/dev/null
cp "$SRC/Info.plist" "$APP/Info.plist"
xcrun --sdk iphoneos swiftc -O -parse-as-library -target arm64-apple-ios16.0 -sdk "$SDK" \
  "$SRC/BossKeysApp.swift" -o "$APP/BossKeys"
codesign --force --sign - "$APP" || true
cd "$ROOT/build" && zip -qr "$ROOT/dist/BOSS-Keys-Panel-2.0-unsigned.ipa" Payload
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
