import AppKit

enum MenuBarIcon: String, CaseIterable, Identifiable {
    case framedLetters, framedPhone, letters, camera
    var id: Self { self }

    var title: String {
        switch self {
        case .framedLetters: L("ADB in a frame")
        case .framedPhone: L("Phone in a frame")
        case .letters: L("ADB")
        case .camera: L("Camera")
        }
    }
}

final class Settings: ObservableObject {
    static let shared = Settings()
    private let store: UserDefaults

    @Published var saveToFile: Bool { didSet { store.set(saveToFile, forKey: "saveToFile") } }
    @Published var folder: URL { didSet { store.set(folder.path, forKey: "folder") } }
    @Published var includeEmulators: Bool { didSet { store.set(includeEmulators, forKey: "includeEmulators") } }
    @Published var showMenuBarIcon: Bool { didSet { store.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var menuBarIcon: MenuBarIcon { didSet { store.set(menuBarIcon.rawValue, forKey: "menuBarIcon") } }
    @Published var language: String? = Localization.chosen { didSet { Localization.choose(language) } }
    @Published var shortcutFailed = false
    @Published var shortcut: Shortcut? {
        didSet {
            // Пустой словарь означает «сочетание отключено», отсутствие ключа — «по умолчанию».
            store.set(shortcut.map { ["key": Int($0.keyCode), "modifiers": Int($0.modifiers)] } ?? [:], forKey: "shortcut")
        }
    }

    var lastDeviceID: String? {
        get { store.string(forKey: "lastDevice") }
        set { store.set(newValue, forKey: "lastDevice") }
    }

    /// Последний введённый адрес телефона, как его набрал пользователь.
    var lastAddress: String {
        get { store.string(forKey: "lastAddress") ?? "" }
        set { store.set(newValue, forKey: "lastAddress") }
    }

    static var defaultFolder: URL {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0].appendingPathComponent("ADB Screenshots")
    }

    init(store: UserDefaults = .standard) {
        self.store = store
        store.register(defaults: ["saveToFile": true, "includeEmulators": true, "showMenuBarIcon": true])
        saveToFile = store.bool(forKey: "saveToFile")
        includeEmulators = store.bool(forKey: "includeEmulators")
        showMenuBarIcon = store.bool(forKey: "showMenuBarIcon")
        menuBarIcon = store.string(forKey: "menuBarIcon").flatMap(MenuBarIcon.init) ?? .framedLetters
        folder = store.string(forKey: "folder").map { URL(fileURLWithPath: $0, isDirectory: true) } ?? Self.defaultFolder
        if let saved = store.dictionary(forKey: "shortcut") {
            if let key = saved["key"] as? Int, let modifiers = saved["modifiers"] as? Int {
                shortcut = Shortcut(keyCode: UInt32(key), modifiers: UInt32(modifiers))
            } else {
                shortcut = nil
            }
        } else {
            shortcut = .standard
        }
    }
}

/// Автозапуск через LaunchAgent: с ним процесс точно знает, что запущен системой
/// (аргумент --background), и не делает лишний снимок при входе.
enum LoginItem {
    static let label = "io.github.danilinus.adb-screenshot"
    static let backgroundFlag = "--background"
    private static var plist: URL {
        URL(fileURLWithPath: NSHomeDirectory() + "/Library/LaunchAgents/\(label).plist")
    }

    static var isEnabled: Bool { FileManager.default.fileExists(atPath: plist.path) }

    /// Приложение могли открыть прямо из образа DMG, а только что скачанное macOS запускает из временной папки.
    /// Оба места доступны только для чтения и потом исчезнут: такой путь запоминать нельзя.
    static var isAvailable: Bool {
        let volume = try? Bundle.main.bundleURL.resourceValues(forKeys: [.volumeIsReadOnlyKey])
        return volume?.volumeIsReadOnly != true && !Bundle.main.bundlePath.contains("/AppTranslocation/")
    }

    static func enable() throws {
        guard let executable = Bundle.main.executablePath else { return }
        let content: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executable, backgroundFlag],
            "RunAtLoad": true,
            "ProcessType": "Interactive",
            "LimitLoadToSessionType": "Aqua",
            "AbandonProcessGroup": true, // не завершать сервер adb вместе с приложением
            "AssociatedBundleIdentifiers": label,
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: content, format: .xml, options: 0)
        try FileManager.default.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: plist, options: .atomic)
    }

    static func disable() throws {
        if isEnabled { try FileManager.default.removeItem(at: plist) }
    }

    /// Приложение могли переместить: обновляем путь. Если прежняя копия на месте, автозапуск остаётся за ней.
    static func refresh() {
        guard isEnabled, isAvailable else { return }
        let content = (try? Data(contentsOf: plist)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) }
        if needsRefresh(content as? [String: Any]) { try? enable() }
    }

    static func needsRefresh(_ content: [String: Any]?) -> Bool {
        guard let executable = (content?["ProgramArguments"] as? [String])?.first else { return true }
        return !FileManager.default.isExecutableFile(atPath: executable)
    }
}
