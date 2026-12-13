#!/usr/bin/env bash
# Pak Elda Admin Android APK builder. Previous iOS builder in git history (run 44).
set -euo pipefail
ROOT="$PWD"
SRC="$ROOT/sources/pak-elda-admin-android"
rm -rf "$ROOT/dist"
mkdir -p "$ROOT/dist"
export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
java -version
echo "ANDROID_HOME=${ANDROID_HOME:-} ANDROID_SDK_ROOT=${ANDROID_SDK_ROOT:-}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
echo "SDK: $SDK"
ls "$SDK/platforms" || true
if [ ! -d "$SDK/platforms/android-34" ]; then
  yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true
  "$SDK/cmdline-tools/latest/bin/sdkmanager" "platforms;android-34" "build-tools;34.0.0"
fi
# icon from b64 (kebab+crown, same as iOS)
mkdir -p "$SRC/app/src/main/res/mipmap-xxxhdpi"
base64 -D -i "$SRC/icon.png.b64" -o "$SRC/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" 2>/dev/null || base64 --decode "$SRC/icon.png.b64" > "$SRC/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png"
# gradle (no wrapper jar in repo; download distribution)
cd /tmp
if [ ! -d gradle-8.7 ]; then
  curl -sL -o gradle.zip https://services.gradle.org/distributions/gradle-8.7-bin.zip
  unzip -q gradle.zip
fi
cd "$SRC"
echo "sdk.dir=$SDK" > local.properties
/tmp/gradle-8.7/bin/gradle assembleDebug --no-daemon --stacktrace
cp app/build/outputs/apk/debug/app-debug.apk "$ROOT/dist/Pak-Elda-Admin-1.0.apk"
ls -lh "$ROOT/dist/"
shasum -a 256 "$ROOT/dist/"*
"$SDK/build-tools/34.0.0/aapt2" dump badging "$ROOT/dist/Pak-Elda-Admin-1.0.apk" | head -n 5 || true
