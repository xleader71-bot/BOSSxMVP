#!/usr/bin/env bash
# HAMZAxCHEATS Keys v1.0 (separate HAMZA key panel app, no login)
set -euo pipefail
ROOT="$PWD"; rm -rf "$ROOT/dist" "$ROOT/build-keys"
mkdir -p "$ROOT/dist" "$ROOT/build-keys/Payload/HamzaKeys.app"
SRC="$ROOT/sources/hamzaxcheats-keys-panel"
APP="$ROOT/build-keys/Payload/HamzaKeys.app"
xcodebuild -version || true
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcrun --sdk iphoneos swiftc -O -parse-as-library -target arm64-apple-ios16.0 -sdk "$SDK" \
  "$SRC/HamzaKeysApp.swift" -o "$APP/HamzaKeys"
cp "$SRC/Info.plist" "$APP/Info.plist"
base64 -D -i "$SRC/AppIcon1024.png.b64" -o /tmp/hamza-icon.png || base64 -d "$SRC/AppIcon1024.png.b64" > /tmp/hamza-icon.png
base64 -D -i "$SRC/HamzaBanner.jpg.b64" -o "$APP/HamzaBanner.jpg" || base64 -d "$SRC/HamzaBanner.jpg.b64" > "$APP/HamzaBanner.jpg"
sips -z 120 120 /tmp/hamza-icon.png --out "$APP/AppIcon60x60@2x.png" >/dev/null
sips -z 180 180 /tmp/hamza-icon.png --out "$APP/AppIcon60x60@3x.png" >/dev/null
sips -z 152 152 /tmp/hamza-icon.png --out "$APP/AppIcon76x76@2x.png" >/dev/null
codesign --force --sign - --timestamp=none "$APP" || true
cd "$ROOT/build-keys" && zip -qr "$ROOT/dist/HAMZAxCHEATS-Keys-unsigned.ipa" Payload
ls -lh "$ROOT/dist/"; shasum -a 256 "$ROOT/dist/"*
