#!/bin/zsh
# Проверка выбора устройства без телефонов: к настоящим устройствам добавляются выдуманные.
#   ./Tools/demo/demo.sh start      включить демо в установленном приложении
#   ./Tools/demo/demo.sh start ip   новая сборка из build/, телефона нет, подключается по любому IP
#   ./Tools/demo/demo.sh stop       вернуть обычный режим
set -euo pipefail
here="${0:A:h}"
app="/Applications/ADB Screenshot.app"
id=io.github.danilinus.adb-screenshot
agent="$HOME/Library/LaunchAgents/$id.plist"
demo="${TMPDIR:-/tmp}/adb-screenshot-demo"
demo="${demo//\/\///}"

quit() {
  launchctl bootout "gui/$(id -u)/$id" 2>/dev/null || true
  local running="($app|$demo/ADB Screenshot.app)/Contents/MacOS/adb-screenshot"
  pkill -f "$running" 2>/dev/null || true
  for _ in {1..30}; do pgrep -f "$running" >/dev/null || return 0; sleep 0.1; done
}

case "${1:-}" in
start)
  if [[ "${2:-}" = ip ]]; then
    [[ -d "$here/../../build/ADB Screenshot.app" ]] || { echo "Сначала запустите ./build.sh"; exit 1; }
    rm -rf "$demo/ADB Screenshot.app"
    mkdir -p "$demo"
    cp -R "$here/../../build/ADB Screenshot.app" "$demo/"
    touch "$demo/ip"
    launch="$demo/ADB Screenshot.app"
  else
    rm -f "$demo/ip"
    launch="$app"
  fi
  [[ -d "$launch" ]] || { echo "Сначала установите приложение в «Программы»."; exit 1; }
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
  [[ -f "$demo/address" ]] || defaults read $id lastAddress > "$demo/address" 2>/dev/null || true
  quit
  open -a "$launch" --env ANDROID_HOME="$demo/sdk" --args --background -folder "$demo/shots"
  if [[ -f "$demo/ip" ]]; then
    echo "Демо включено. Сделайте снимок и подключите телефон по любому IP; адрес на .99 не ответит."
  else
    echo "Демо включено. Сделайте снимок: появится меню с выдуманными устройствами."
  fi
  echo "Снимки складываются в $demo/shots"
  ;;
stop)
  quit
  if [[ -s "$demo/last" ]]; then defaults write $id lastDevice "$(<"$demo/last")"; else defaults delete $id lastDevice 2>/dev/null || true; fi
  if [[ -s "$demo/address" ]]; then defaults write $id lastAddress "$(<"$demo/address")"; else defaults delete $id lastAddress 2>/dev/null || true; fi
  rm -rf "$demo"
  if [[ -f "$agent" ]]; then launchctl bootstrap "gui/$(id -u)" "$agent"; else open -a "$app" --args --background; fi
  echo "Обычный режим."
  ;;
*) sed -n '2,5p' "$0"; exit 1 ;;
esac
