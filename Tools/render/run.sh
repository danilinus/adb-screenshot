#!/bin/zsh
# Обновляет docs/images. Сначала нужен ./build.sh.
# Папка и языки в аргументах, чтобы посмотреть другие переводы: run.sh build/langs de ja
set -euo pipefail
cd "${0:A:h}/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R "build/ADB Screenshot.app" "$tmp/render.app"
# Свой идентификатор, чтобы не читать и не менять настройки установленного приложения.
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier io.github.danilinus.adb-screenshot.render" "$tmp/render.app/Contents/Info.plist"
bin="$tmp/render.app/Contents/MacOS/adb-screenshot"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" \
  Sources/{Localization,ADB,AddressField,HotKey,Settings,StatusIcon,HUD,SettingsWindow}.swift Tools/render/main.swift -o "$bin"
out="${1:-docs/images}"
langs=("${@:2}")
(( $#langs )) || langs=(ru en)
for lang in $langs; do
  mkdir -p "$out/$lang"
  "$bin" "$PWD/$out/$lang" -AppleLanguages "($lang)" &
done
wait
sips -s format png -Z 512 "build/ADB Screenshot.app/Contents/Resources/AppIcon.icns" --out docs/images/icon.png >/dev/null
