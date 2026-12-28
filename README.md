<div align="center">

<img src="docs/images/icon.png" width="144" height="144" alt="Значок ADB Screenshot">

# ADB Screenshot

**Снимок экрана Android-устройства сразу в буфер обмена Mac**

Из Spotlight или по сочетанию клавиш, без Android Studio и терминала.

[![Релиз](https://img.shields.io/github/v/release/danilinus/adb-screenshot-macos?label=релиз&color=0E8A5A)](https://github.com/danilinus/adb-screenshot-macos/releases/latest)
[![Сборка](https://github.com/danilinus/adb-screenshot-macos/actions/workflows/build.yml/badge.svg)](https://github.com/danilinus/adb-screenshot-macos/actions/workflows/build.yml)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)](#установка)
[![Лицензия: MIT](https://img.shields.io/badge/лицензия-MIT-1565C0)](LICENSE)

[English](README.en.md) · **Русский** · [Версия для Windows](https://github.com/danilinus/adb-screenshot-windows)

<img src="docs/images/ru/preview.png" width="220" alt="Превью снимка с подписью «Скопировано и сохранено»">
&nbsp;&nbsp;
<img src="docs/images/ru/settings.png" width="400" alt="Окно настроек">

</div>

## Возможности

- **Запуск из Spotlight.** Наберите `adb` или `скриншот` и нажмите Enter: снимок уже в буфере, а фокус вернулся в программу, где вы работали.
- **Глобальное сочетание клавиш.** По умолчанию <kbd>⌥</kbd><kbd>⇧</kbd><kbd>A</kbd>, меняется в настройках.
- **Превью в углу экрана.** Снимок можно перетащить оттуда в другую программу или папку. Щелчок открывает его, правый щелчок — меню с Finder и настройками.
- **Сохранение в папку.** По умолчанию `~/Pictures/ADB Screenshots`; папку можно сменить, а сохранение — выключить.
- **Несколько устройств.** Откроется меню у курсора: первым стоит последнее использованное, затем телефоны, затем эмуляторы. Enter выбирает первое.
- **USB и Wi‑Fi.** Если телефон не найден, его можно подключить по IP прямо из уведомления: нажмите Enter, последний адрес уже подставлен. Стрелка вправо дописывает адрес вашей сети по частям, пробел ставит точку. Телефон, подключённый обоими способами, показывается один раз.

Интерфейс на 13 языках: русский, английский, украинский, польский, немецкий, французский, испанский, итальянский, португальский (Бразилия), турецкий, китайский (упрощённый), японский и корейский. По умолчанию язык как в системе, другой можно выбрать в настройках.

Нашли неточность в переводе? Исправьте `Resources/<язык>.lproj/Localizable.strings` и пришлите pull request.

## Установка

Нужны macOS 14 или новее и `adb`. Он ставится вместе с Android Studio или отдельно: `brew install --cask android-platform-tools`.

**Через [Homebrew](https://brew.sh/)**

```bash
brew install danilinus/tap/adb-screenshot
```

Затем откройте приложение из «Программ» и выполните шаги 3 и 4 ниже. Обновление: `brew upgrade adb-screenshot`; новая версия заработает после перезапуска приложения.

**Вручную**

1. Скачайте `ADB-Screenshot.dmg` со [страницы релиза](https://github.com/danilinus/adb-screenshot-macos/releases/latest). Файл один для Intel и Apple Silicon.
2. Откройте его и перетащите приложение в «Программы», затем запустите оттуда. В русской macOS оно называется «ADB Скриншот».
3. macOS не даст запустить приложение: оно не заверено Apple. Откройте «Системные настройки» → «Конфиденциальность и безопасность» и нажмите «Всё равно открыть». Это нужно один раз.
4. Чтобы сочетание клавиш работало всегда, включите «Запускать при входе в систему» в настройках приложения.

На телефоне должна быть включена [отладка по USB](https://developer.android.com/studio/debug/dev-options?hl=ru). Для Wi‑Fi на Android 11 и новее телефон нужно один раз [связать с Mac](https://developer.android.com/tools/adb?hl=ru#connect-to-a-device-over-wi-fi) командой `adb pair` или в Android Studio. При подключении по Wi‑Fi macOS может спросить разрешение на доступ к локальной сети.

## Настройки

Откройте их из значка **ADB** в строке меню; вид значка тоже можно выбрать. Если значок скрыт — правым щелчком по превью снимка.

`adb` ищется в `$ANDROID_HOME` и `$ANDROID_SDK_ROOT`, затем в `~/Library/Android/sdk`, Homebrew и MacPorts.

## Приватность

Приложение обращается только к `adb` на вашем Mac. Аналитики и собственных сетевых запросов в нём нет, снимки никуда не отправляются.

## Сборка

Нужен Xcode 16 или новее либо его Command Line Tools.

```bash
./build.sh             # build/ADB Screenshot.app, Intel + Apple Silicon
./test.sh              # проверки с подставным adb, телефон не нужен
./Tools/dmg/build.sh   # build/ADB-Screenshot.dmg, после build.sh
```

`Tools/demo/demo.sh start` запускает установленное приложение с двумя выдуманными телефонами и эмулятором, чтобы проверить меню выбора; `start ip` — сборку из `build/` без телефона, чтобы проверить подключение по IP; `stop` возвращает всё обратно.

`Tools/render/run.sh` обновляет картинки для этой страницы, иконку рисует `Tools/icon`.

### Выпуск версии

Поднимите версию в `Resources/Info.plist`, опишите её в [CHANGELOG.md](CHANGELOG.md) и отправьте тег `vX.Y.Z`. GitHub Actions соберёт приложение и создаст релиз. [Каталог Homebrew](https://github.com/danilinus/homebrew-tap) подхватит его в течение суток, сразу — `gh workflow run update -R danilinus/homebrew-tap`.

## Удаление

Выключите «Запускать при входе в систему», завершите приложение и удалите его из «Программ». Если ставили через Homebrew: `brew uninstall --zap adb-screenshot`.

## Лицензия

[MIT](LICENSE). Проект не связан с Google; Android — товарный знак Google LLC.
