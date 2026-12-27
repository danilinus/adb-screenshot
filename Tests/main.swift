import Foundation

// Проверки без телефона: вместо adb подставляется Tests/fake-adb.
var failures = 0
func check(_ ok: Bool, _ name: String) {
    print(ok ? "ok   " : "FAIL ", name)
    if !ok { failures += 1 }
}
func adb(_ scenario: String) -> ADB {
    setenv("FAKE_ADB", scenario, 1)
    return ADB(path: CommandLine.arguments[1])
}
func names(_ scenario: String, emulators: Bool = true, last: String? = nil) -> [String] {
    ((try? adb(scenario).devices(includeEmulators: emulators, lastUsedID: last)) ?? []).map(\.name)
}
func errorTitle(_ scenario: String, emulators: Bool = true) -> String? {
    do { _ = try adb(scenario).devices(includeEmulators: emulators, lastUsedID: nil); return nil } catch { return (error as? ShotError)?.title }
}

check(names("mixed") == ["Pixel USB", "Nord WiFi", "Pixel 8 API 35", "Remote AVD"], "телефоны раньше эмуляторов, USB раньше Wi‑Fi")
check(names("mixed", last: "WIFI1") == ["Nord WiFi", "Pixel USB", "Pixel 8 API 35", "Remote AVD"], "последнее использованное первым")
check(names("mixed", last: "emulator:Pixel_8_API_35").first == "Pixel 8 API 35", "последним мог быть и эмулятор")
check(names("mixed", last: "gone") == names("mixed"), "неизвестное последнее не меняет порядок")
check(names("mixed", emulators: false) == ["Pixel USB", "Nord WiFi"], "эмуляторы можно отключить")
check(names("same") == ["Pixel USB"], "один телефон по USB и Wi‑Fi не двоится")
check((try? adb("same").devices(includeEmulators: true, lastUsedID: nil))?.first?.connection == "USB", "из двух подключений выбран USB")
check(errorTitle("none") == "No device connected", "нет устройств")
check(errorTitle("unauthorized") == "Device access denied", "нет разрешения на отладку")
check(errorTitle("offline") == "Device is offline", "офлайн")
check(errorTitle("emulator", emulators: false) == "No device connected", "только эмулятор при отключённых эмуляторах")
check(names("emulator") == ["Pixel 8 API 35"], "единственный эмулятор")

let phone = Device(serial: "usb1", id: "USB1", name: "Pixel USB", isEmulator: false)
check((try? adb("mixed").screenshot(phone))?.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]), "предупреждение перед PNG отбрасывается")
check((try? adb("broken").screenshot(phone)) == nil, "вывод без PNG — ошибка")

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let day = Date(timeIntervalSince1970: 0)
let first = try! ShotFile.save(Data([1]), deviceName: "A/B:C", in: folder, date: day)
let second = try! ShotFile.save(Data([2]), deviceName: "A/B:C", in: folder, date: day)
check(first.lastPathComponent.hasPrefix("A-B-C ") && first.deletingLastPathComponent().path == folder.path, "имя файла без запрещённых символов")
check(first != second && (try? Data(contentsOf: first)) == Data([1]), "снимки за одну секунду не затирают друг друга")
try? FileManager.default.removeItem(at: folder)

let suite = "adb-screenshot-tests-\(UUID().uuidString)"
let store = UserDefaults(suiteName: suite)!
let s = Settings(store: store)
check(s.shortcut == .standard && s.saveToFile && s.menuBarIcon == .framedLetters, "настройки по умолчанию")
s.shortcut = nil; s.saveToFile = false; s.folder = folder
let again = Settings(store: store)
check(again.shortcut == nil && !again.saveToFile && again.folder.path == folder.path, "настройки сохраняются, сочетание можно отключить")
s.shortcut = Shortcut(keyCode: 122, modifiers: 256)
check(Settings(store: store).shortcut?.label == "⌘F1", "своё сочетание сохраняется")
s.menuBarIcon = .framedPhone
check(Settings(store: store).menuBarIcon == .framedPhone, "выбранный значок сохраняется")
store.set("unknown", forKey: "menuBarIcon")
check(Settings(store: store).menuBarIcon == .framedLetters, "неизвестный значок заменяется обычным")
store.removePersistentDomain(forName: suite)

check(!LoginItem.needsRefresh(["ProgramArguments": ["/bin/sh"]]), "вторая копия не перехватывает автозапуск")
check(LoginItem.needsRefresh(["ProgramArguments": ["/nope/app"]]) && LoginItem.needsRefresh(nil), "после перемещения путь обновляется")

let codes = ["en", "ru", "pt-BR", "zh-Hans"]
check(Localization.best(for: ["ru-PL", "en"], from: codes) == "ru", "язык с регионом находит перевод")
check(Localization.best(for: ["xx", "pt-BR"], from: codes) == "pt-BR", "берётся следующий язык из списка системы")
check(Localization.best(for: [], from: codes) == nil, "язык не выбран")

check(Localization.named(["ru", "de", "Base", "ru", "de"]).map(\.name).sorted() == ["Deutsch", "Русский"], "языки в списке не повторяются")

// Во всех переводах должны быть те же строки и подстановки, что и в английском.
let resources = URL(fileURLWithPath: CommandLine.arguments[2])
func strings(_ language: String) -> [String: String] {
    (NSDictionary(contentsOf: resources.appendingPathComponent("\(language).lproj/Localizable.strings")) as? [String: String]) ?? [:]
}
let english = strings("en")
let info = NSDictionary(contentsOf: resources.appendingPathComponent("Info.plist"))
let declared = Set(info?["CFBundleLocalizations"] as? [String] ?? [])
let folders = Set((try! FileManager.default.contentsOfDirectory(atPath: resources.path)).filter { $0.hasSuffix(".lproj") }.map { String($0.dropLast(6)) })
check(!english.isEmpty && declared == folders, "все папки переводов перечислены в Info.plist")
for language in folders.sorted() {
    let translated = strings(language)
    let same = translated.allSatisfy { key, value in
        !value.isEmpty && value.components(separatedBy: "%@").count == key.components(separatedBy: "%@").count
    }
    check(Set(translated.keys) == Set(english.keys) && same, "перевод полный: \(language)")
}

print(failures == 0 ? "Все проверки пройдены" : "Ошибок: \(failures)")
exit(failures == 0 ? 0 : 1)
