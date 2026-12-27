#!/bin/zsh
# Собирает build/ADB-Screenshot.dmg. Сначала нужен ./build.sh.
set -euo pipefail
cd "${0:A:h}/../.."
name="ADB Screenshot"
app="build/$name.app"
dmg=build/ADB-Screenshot.dmg
tmp=$(mktemp -d)
volume=""
cleanup() {
  [[ -n "$volume" ]] && hdiutil detach -quiet -force "$volume" || true
  rm -rf "$tmp"
}
trap cleanup EXIT
attach() { volume=$(hdiutil attach -nobrowse "$@" | awk -F'\t' '/\/Volumes\// {print $NF}'); [[ -d "$volume" ]]; }
detach() { hdiutil detach -quiet "$volume" || { sleep 3; hdiutil detach -quiet -force "$volume"; }; volume=""; }

python3 -m venv "$tmp/venv"
"$tmp/venv/bin/pip" install --quiet --disable-pip-version-check -r Tools/dmg/requirements.txt
swiftc Tools/dmg/main.swift -o "$tmp/background"
"$tmp/background" "$tmp/bg.png" 1
"$tmp/background" "$tmp/bg@2x.png" 2

mkdir "$tmp/root"
ditto "$app" "$tmp/root/$name.app"
ln -s /Applications "$tmp/root/Applications"
tiffutil -cathidpicheck "$tmp/bg.png" "$tmp/bg@2x.png" -out "$tmp/root/.background.tiff" 2>/dev/null
cp "$app/Contents/Resources/AppIcon.icns" "$tmp/root/.VolumeIcon.icns"

hdiutil create -quiet -volname "$name" -srcfolder "$tmp/root" -fs HFS+ -format UDRW "$tmp/rw.dmg"
attach "$tmp/rw.dmg"
"$tmp/venv/bin/python" Tools/dmg/layout.py "$volume"
xcrun SetFile -a C "$volume" # у тома свой значок
rm -rf "$volume/.fseventsd"
detach
rm -f "$dmg"
hdiutil convert -quiet "$tmp/rw.dmg" -format ULMO -o "$dmg"

# Подпись в готовом образе должна остаться целой: посторонние метки Finder её ломают.
attach -readonly "$dmg"
codesign --verify --deep --strict "$volume/$name.app"
detach
echo "Готово: $dmg"
