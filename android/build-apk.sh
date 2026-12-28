#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/android/app"
BUILD="$APP/build"
SDK="${ANDROID_HOME:-/opt/android-sdk}"
BT="$SDK/build-tools/35.0.0"
PLATFORM="$SDK/platforms/android-35/android.jar"
OUT="$ROOT/android/ScanDoc.apk"

rm -rf "$BUILD" "$APP/src/main/assets/public"
mkdir -p "$BUILD/res" "$BUILD/gen" "$BUILD/obj" "$BUILD/dex" "$APP/src/main/assets/public"
cp -a "$ROOT/public/." "$APP/src/main/assets/public/"
rm -f "$APP/src/main/assets/public/ScanDoc.apk"

"$BT/aapt2" compile --dir "$APP/src/main/res" -o "$BUILD/res/compiled.zip"

"$BT/aapt2" link \
  -I "$PLATFORM" \
  --manifest "$APP/src/main/AndroidManifest.xml" \
  -A "$APP/src/main/assets" \
  --java "$BUILD/gen" \
  -o "$BUILD/app-unaligned.apk" \
  "$BUILD/res/compiled.zip"

javac --release 17 -cp "$PLATFORM" -d "$BUILD/obj" \
  "$BUILD/gen/io/github/rolandpj/scandoc/R.java" \
  "$APP/src/main/java/io/github/rolandpj/scandoc/ShareProvider.java" \
  "$APP/src/main/java/io/github/rolandpj/scandoc/MainActivity.java"

"$BT/d8" --min-api 24 --lib "$PLATFORM" --output "$BUILD/dex" \
  $(find "$BUILD/obj" -name '*.class')

(cd "$BUILD/dex" && zip -q "$BUILD/app-unaligned.apk" classes.dex)

"$BT/zipalign" -p -f 4 "$BUILD/app-unaligned.apk" "$BUILD/app-aligned.apk"

KEYSTORE="$HOME/.android/debug.keystore"
if [ ! -f "$KEYSTORE" ]; then
  mkdir -p "$HOME/.android"
  keytool -genkeypair -v -keystore "$KEYSTORE" -storepass android -alias androiddebugkey \
    -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"
fi

"$BT/apksigner" sign --ks "$KEYSTORE" --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey --out "$OUT" "$BUILD/app-aligned.apk"

"$BT/apksigner" verify "$OUT"
ls -lh "$OUT"
