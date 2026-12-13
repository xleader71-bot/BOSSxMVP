#!/usr/bin/env bash
# BOSS Tube builder (from-scratch SwiftUI, swiftc). Restore WQ builder from git history / build 137 script if needed.
set -euo pipefail
ROOT="$PWD"
SRC="$ROOT/sources/boss-tube"
APP="$ROOT/dist-ipa/Payload/BossTube.app"
rm -rf "$ROOT/dist-ipa" "$ROOT/dist"
mkdir -p "$APP" "$ROOT/dist"
xcodebuild -version || true
base64 -D -i "$SRC/AppIcon1024.png.b64" -o "$SRC/AppIcon1024.png" 2>/dev/null || base64 --decode "$SRC/AppIcon1024.png.b64" > "$SRC/AppIcon1024.png"
base64 -D -i "$SRC/BossBanner.jpg.b64" -o "$APP/BossBanner.jpg" 2>/dev/null || base64 --decode "$SRC/BossBanner.jpg.b64" > "$APP/BossBanner.jpg"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcrun --sdk iphoneos swiftc \
  -target arm64-apple-ios16.0 \
  -sdk "$SDK" \
  -parse-as-library -O \
  -module-name BossTube \
  "$SRC/BossTubeApp.swift" \
  -o "$APP/BossTube"
cp "$SRC/Info.plist" "$APP/Info.plist"
sips -z 180 180 "$SRC/AppIcon1024.png" --out "$APP/AppIcon60x60@3x.png" >/dev/null
sips -z 120 120 "$SRC/AppIcon1024.png" --out "$APP/AppIcon60x60@2x.png" >/dev/null
sips -z 152 152 "$SRC/AppIcon1024.png" --out "$APP/AppIcon76x76@2x.png" >/dev/null
sips -z 167 167 "$SRC/AppIcon1024.png" --out "$APP/AppIcon83.5x83.5@2x.png" >/dev/null
cp "$SRC/AppIcon1024.png" "$APP/AppIcon1024.png"
printf 'APPL????' > "$APP/PkgInfo"
codesign --force --sign - "$APP" || true
cd "$ROOT/dist-ipa"
zip -qry "$ROOT/dist/BOSS-Tube-unsigned.ipa" Payload
cd "$ROOT"
ls -lh dist/
shasum -a 256 dist/*
