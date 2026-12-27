#!/bin/zsh
# Проверки без телефона и эмулятора.
set -euo pipefail
cd "${0:A:h}"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" \
  Sources/Localization.swift Sources/ADB.swift Sources/AddressField.swift Sources/HotKey.swift Sources/Settings.swift Tests/main.swift -o "$out/tests"
"$out/tests" "$PWD/Tests/fake-adb" "$PWD/Resources"
