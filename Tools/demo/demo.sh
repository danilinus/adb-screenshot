#!/bin/zsh
# Проверка выбора устройства без телефонов: к настоящим устройствам добавляются выдуманные.
#   ./Tools/demo/demo.sh start   включить демо в установленном приложении
#   ./Tools/demo/demo.sh stop    вернуть обычный режим
set -euo pipefail
here="${0:A:h}"
app="/Applications/ADB Screenshot.app"
id=io.github.danilinus.adb-screenshot
agent="$HOME/Library/LaunchAgents/$id.plist"
demo="${TMPDIR:-/tmp}/adb-screenshot-demo"
demo="${demo//\/\///}"

quit() {
  launchctl bootout "gui/$(id -u)/$id" 2>/dev/null || true
  pkill -f "$app/Contents/MacOS/adb-screenshot" 2>/dev/null || true
  for _ in {1..30}; do pgrep -f "$app/Contents/MacOS/adb-screenshot" >/dev/null || return 0; sleep 0.1; done
}

case "${1:-}" in
start)
  [[ -d "$app" ]] || { echo "Сначала установите приложение в «Программы»."; exit 1; }
  mkdir -p "$demo/sdk/platform-tools" "$demo/shots"
  swiftc "$here/main.swift" -o "$demo/draw"
  "$demo/draw" "$demo"
  real=""
  for c in "${ANDROID_HOME:-}/platform-tools/adb" "$HOME/Library/Android/sdk/platform-tools/adb" \
           /opt/homebrew/bin/adb /usr/local/bin/adb /opt/local/bin/adb; do
    [[ -x "$c" ]] && { real="$c"; break; }
  done
  print -r -- "$real" > "$demo/real-adb"
  cp "$here/adb" "$demo/sdk/platform-tools/adb"
  # Последнее устройство запоминаем, чтобы stop вернул его.
  [[ -f "$demo/last" ]] || defaults read $id lastDevice > "$demo/last" 2>/dev/null || true
  quit
  open -a "$app" --env ANDROID_HOME="$demo/sdk" --args --background -folder "$demo/shots"
  echo "Демо включено. Сделайте снимок: появится меню с выдуманными устройствами."
  echo "Снимки складываются в $demo/shots"
  ;;
stop)
  quit
  if [[ -s "$demo/last" ]]; then defaults write $id lastDevice "$(<"$demo/last")"; else defaults delete $id lastDevice 2>/dev/null || true; fi
  rm -rf "$demo"
  if [[ -f "$agent" ]]; then launchctl bootstrap "gui/$(id -u)" "$agent"; else open -a "$app" --args --background; fi
  echo "Обычный режим."
  ;;
*) sed -n '2,4p' "$0"; exit 1 ;;
esac
