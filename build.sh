#!/bin/zsh
# Собирает build/ADB Screenshot.app (Intel и Apple Silicon) и архив для релиза.
set -euo pipefail
cd "${0:A:h}"
APP="build/ADB Screenshot.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" build/tmp

pids=()
for arch in x86_64 arm64; do
  swiftc -O -whole-module-optimization -swift-version 5 -module-name ADBScreenshot -target $arch-apple-macosx14.0 \
    Sources/*.swift -o build/tmp/app-$arch & pids+=($!)
done
(swiftc Tools/icon/main.swift -o build/tmp/icon && build/tmp/icon build/tmp/AppIcon.iconset) & pids+=($!)
for pid in $pids; do wait $pid; done

lipo -create build/tmp/app-x86_64 build/tmp/app-arm64 -output "$APP/Contents/MacOS/adb-screenshot"
strip -x "$APP/Contents/MacOS/adb-screenshot"
cp Resources/Info.plist "$APP/Contents/"
mkdir "$APP/Contents/Resources"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
iconutil -c icns build/tmp/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf build/tmp

codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" build/ADB-Screenshot.zip
echo "Готово: $APP"
