#!/usr/bin/env bash
set -euo pipefail
ROOT="$PWD"
rm -rf "$ROOT/dist" /tmp/boss-lg-src
mkdir -p "$ROOT/dist" /tmp/boss-lg-src
base64 -D -i "$ROOT/sources/boss-lg.zip.b64" -o /tmp/boss-lg.zip || base64 -d "$ROOT/sources/boss-lg.zip.b64" > /tmp/boss-lg.zip
shasum -a 256 /tmp/boss-lg.zip
unzip -q /tmp/boss-lg.zip -d /tmp/boss-lg-src
APP=/tmp/Payload/BOSSxMVP.app
rm -rf /tmp/Payload
mkdir -p "$APP"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
echo "SDK: $SDK"
xcrun swiftc -sdk "$SDK" -target arm64-apple-ios17.0 -parse-as-library -O \
  $(find /tmp/boss-lg-src/SwiftUI-Source -name '*.swift' | sort) \
  -o "$APP/BOSSxMVP"
cat > "$APP/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDisplayName</key><string>BOSSxMVP</string>
<key>CFBundleExecutable</key><string>BOSSxMVP</string>
<key>CFBundleIdentifier</key><string>com.bossxmvp.app</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>BOSSxMVP</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>3.0.1</string>
<key>CFBundleVersion</key><string>18</string>
<key>LSRequiresIPhoneOS</key><true/>
<key>MinimumOSVersion</key><string>17.0</string>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
<key>UILaunchStoryboardName</key><string></string>
<key>UIRequiredDeviceCapabilities</key><array><string>arm64</string></array>
<key>UISupportedInterfaceOrientations</key><array><string>UIInterfaceOrientationPortrait</string></array>
</dict></plist>
PLIST
printf 'APPL????' > "$APP/PkgInfo"
codesign --force --sign - "$APP" || true
cd /tmp && zip -qr "$ROOT/dist/BOSSxMVP-LiquidGlass-3.0.1-unsigned.ipa" Payload
ls -lh "$ROOT/dist/"
shasum -a 256 "$ROOT/dist/"*

# race lg
# race lg2
