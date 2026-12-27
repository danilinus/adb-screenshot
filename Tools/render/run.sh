#!/bin/zsh
# Обновляет docs/images. Сначала нужен ./build.sh.
set -euo pipefail
cd "${0:A:h}/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R "build/ADB Screenshot.app" "$tmp/render.app"
bin="$tmp/render.app/Contents/MacOS/adb-screenshot"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" \
  Sources/{ADB,HotKey,Settings,StatusIcon,HUD,SettingsWindow}.swift Tools/render/main.swift -o "$bin"
mkdir -p docs/images/{ru,en}
for lang in ru en; do "$bin" "$PWD/docs/images/$lang" -AppleLanguages "($lang)"; done
sips -s format png -Z 512 "build/ADB Screenshot.app/Contents/Resources/AppIcon.icns" --out docs/images/icon.png >/dev/null
