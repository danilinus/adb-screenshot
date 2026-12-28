<div align="center">

<img src="docs/images/icon.png" width="144" height="144" alt="ADB Screenshot icon">

# ADB Screenshot

**Android screenshots straight to your Mac's clipboard**

From Spotlight or with a keyboard shortcut. No Android Studio, no terminal.

[![Release](https://img.shields.io/github/v/release/danilinus/adb-screenshot-macos?color=0E8A5A)](https://github.com/danilinus/adb-screenshot-macos/releases/latest)
[![Build](https://github.com/danilinus/adb-screenshot-macos/actions/workflows/build.yml/badge.svg)](https://github.com/danilinus/adb-screenshot-macos/actions/workflows/build.yml)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#installation)
[![License: MIT](https://img.shields.io/badge/license-MIT-1565C0)](LICENSE)

**English** · [Русский](README.md) · [Windows version](https://github.com/danilinus/adb-screenshot-windows)

<img src="docs/images/en/preview.png" width="220" alt="Screenshot preview labelled “Copied and saved”">
&nbsp;&nbsp;
<img src="docs/images/en/settings.png" width="400" alt="Settings window">

</div>

## Features

- **Spotlight.** Type `adb`, press Enter: the screenshot is in the clipboard and focus returns to the app you were using.
- **Global shortcut.** <kbd>⌥</kbd><kbd>⇧</kbd><kbd>A</kbd> by default; change it in Settings.
- **Preview in the corner.** Drag the screenshot from it into another app or folder. Click to open it, right-click for Finder and Settings.
- **Saving to a folder.** `~/Pictures/ADB Screenshots` by default; pick another folder or turn saving off.
- **Several devices.** A menu opens at the cursor: the last used device first, then phones, then emulators. Enter picks the first one.
- **USB and Wi‑Fi.** If no phone is found, connect one by IP right from the notification: press Enter, and the last address is already filled in. Right arrow adds your network's address part by part, and space types a dot. A phone connected both ways is listed once.

The interface is available in 13 languages: English, Russian, Ukrainian, Polish, German, French, Spanish, Italian, Portuguese (Brazil), Turkish, Chinese (Simplified), Japanese and Korean. It follows your macOS language by default; pick another one in Settings.

Spotted a translation mistake? Edit `Resources/<language>.lproj/Localizable.strings` and send a pull request.

## Installation

You need macOS 14 or later and `adb`. It comes with Android Studio, or install it separately: `brew install --cask android-platform-tools`.

**With [Homebrew](https://brew.sh/)**

```bash
brew install danilinus/tap/adb-screenshot
```

Then open the app from Applications and follow steps 3 and 4 below. To update, run `brew upgrade adb-screenshot` and restart the app.

**Manually**

1. Download `ADB-Screenshot.dmg` from the [latest release](https://github.com/danilinus/adb-screenshot-macos/releases/latest). One file covers Intel and Apple Silicon.
2. Open it, drag the app to Applications, then launch it from there.
3. macOS will block the app because it is not notarized by Apple. Open System Settings → Privacy & Security and click Open Anyway. You only need to do this once.
4. To keep the shortcut available, turn on Launch at login in the app's Settings.

[USB debugging](https://developer.android.com/studio/debug/dev-options) must be enabled on the phone. For Wi‑Fi on Android 11 or later, [pair the phone](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi) with your Mac once, using `adb pair` or Android Studio. When connecting over Wi‑Fi, macOS may ask for permission to access the local network.

## Settings

Open them from the **ADB** icon in the menu bar; you can also pick another icon there. If the icon is hidden, right-click the screenshot preview.

The app looks for `adb` in `$ANDROID_HOME` and `$ANDROID_SDK_ROOT`, then in `~/Library/Android/sdk`, Homebrew and MacPorts.

## Privacy

The app only talks to `adb` on your Mac. It has no analytics, makes no network requests of its own and sends your screenshots nowhere.

## Building

Requires Xcode 16 or later, or its Command Line Tools.

```bash
./build.sh             # build/ADB Screenshot.app, Intel + Apple Silicon
./test.sh              # checks against a fake adb, no phone needed
./Tools/dmg/build.sh   # build/ADB-Screenshot.dmg, after build.sh
```

`Tools/demo/demo.sh start` runs the installed app with two made-up phones and an emulator so you can try the device menu; `start ip` runs the build from `build/` with no phone so you can try connecting by IP; `stop` puts everything back.

## Uninstalling

Turn off Launch at login, quit the app and delete it from Applications. If you used Homebrew: `brew uninstall --zap adb-screenshot`.

## License

[MIT](LICENSE). Not affiliated with Google. Android is a trademark of Google LLC.
