import AppKit
import Combine
import os

let log = Logger(subsystem: "io.github.danilinus.adb-screenshot", category: "app")

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings.shared
    private let settingsWindow = SettingsWindow()
    private lazy var hud = HUD()
    private var statusItem: NSStatusItem?
    private var observers: Set<AnyCancellable> = []
    private var busy = false
    private var chosen: Device?
    private var lastShot: (png: Data, file: URL?, device: String, date: Date)?
    private var temporaryShot: URL?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        LoginItem.refresh()
        settings.$showMenuBarIcon.combineLatest(settings.$menuBarIcon)
            .sink { [weak self] in self?.setStatusItem(visible: $0, icon: $1) }
            .store(in: &observers)

        // Значение приходит до записи в настройки, поэтому обновляем на следующем проходе.
        settings.$language.dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.languageChanged() }
            .store(in: &observers)

        HotKeyCenter.shared.onPress = { [weak self] in self?.capture(from: "hotkey") }
        let registered = HotKeyCenter.shared.register(settings.shortcut)
        settings.shortcutFailed = !registered
        log.notice("hotkey registered: \(registered)")
        if !registered, let shortcut = settings.shortcut {
            hud.show(.failed(title: L("Shortcut %@ is taken", shortcut.label), detail: L("Choose another one in Settings")),
                     for: 6, menu: makeContextMenu(hasShot: false), onClick: { [weak self] in self?.openSettings() })
        }

        // При входе в систему приложение только ждёт сочетания клавиш, снимок не делает.
        if !CommandLine.arguments.contains(LoginItem.backgroundFlag) {
            NSApp.hide(nil)
            capture(from: "launch")
        }
    }

    /// Повторный запуск из Spotlight, когда приложение уже работает в фоне.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSApp.hide(nil) // вернуть фокус программе, в которой работал пользователь
        capture(from: "reopen")
        return false
    }

    // MARK: Снимок

    /// С адресом сначала подключает телефон по сети и снимает именно его.
    func capture(from source: String, connectingTo address: String? = nil) {
        guard !busy else { return }
        busy = true
        log.notice("capture requested: \(source, privacy: .public)")
        hud.show(.working(address == nil ? L("Taking a screenshot…") : L("Connecting…")), for: nil)
        let includeEmulators = settings.includeEmulators
        let lastID = settings.lastDeviceID
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let adb = try ADB.locate()
                if let address {
                    let device = try adb.connect(to: address)
                    DispatchQueue.main.async { self.hud.show(.working(L("Taking a screenshot…")), for: nil) }
                    let png = try adb.screenshot(device)
                    DispatchQueue.main.async { self.finish(png, device) }
                    return
                }
                let devices = try adb.devices(includeEmulators: includeEmulators, lastUsedID: lastID)
                var device = devices[0]
                if devices.count > 1 {
                    guard let picked = DispatchQueue.main.sync(execute: { self.choose(devices) }) else {
                        DispatchQueue.main.async { self.busy = false }
                        return
                    }
                    device = picked
                }
                let png = try adb.screenshot(device)
                DispatchQueue.main.async { self.finish(png, device) }
            } catch {
                let e = error as? ShotError ?? ShotError(title: L("Error"), detail: error.localizedDescription)
                DispatchQueue.main.async { self.fail(e) }
            }
        }
    }

    private func fail(_ error: ShotError) {
        busy = false
        log.error("capture failed: \(error.title, privacy: .public)")
        let connect = error.offersConnect ? { [weak self] in self?.askAddress() ?? () } : nil
        hud.show(.failed(title: error.title, detail: error.detail, connect: connect), for: connect == nil ? 4 : 8,
                 menu: makeContextMenu(hasShot: false))
    }

    private func askAddress() {
        hud.show(.address(last: settings.lastAddress, connect: { [weak self] text in
            guard let self, let address = ADB.address(from: text) else { return }
            self.settings.lastAddress = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ":")))
            self.capture(from: "address", connectingTo: address)
        }, cancel: { [weak self] in self?.hud.hide() }), for: nil)
    }

    private func finish(_ png: Data, _ device: Device) {
        guard let image = NSImage(data: png), let rep = image.representations.first else {
            return fail(ShotError(title: L("The screenshot is damaged"), detail: device.name))
        }
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        if let tiff = image.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        NSPasteboard.general.clearContents()
        guard NSPasteboard.general.writeObjects([item]) else {
            return fail(ShotError(title: L("Could not copy"), detail: L("The clipboard is not available")))
        }

        busy = false
        settings.lastDeviceID = device.id
        var file: URL?
        var warning: String?
        if settings.saveToFile {
            do { file = try ShotFile.save(png, deviceName: device.name, in: settings.folder) } catch {
                warning = L("Could not save the file")
                log.error("save failed: \(error.localizedDescription)")
            }
        }
        lastShot = (png, file, device.name, Date())
        temporaryShot = nil
        log.notice("copied \(rep.pixelsWide)x\(rep.pixelsHigh), saved: \(file != nil)")
        hud.show(.done(image: image, device: device.name, saved: file?.path, warning: warning), for: 4,
                 menu: makeContextMenu(hasShot: true), dragFile: { [weak self] in self?.lastShotFile() },
                 onClick: { [weak self] in self?.openLastShot() })
    }

    /// Меню у курсора; первый пункт сразу под ним, так что достаточно клика или Enter.
    private func choose(_ devices: [Device]) -> Device? {
        hud.hide()
        chosen = nil
        let menu = NSMenu()
        menu.addItem(.sectionHeader(title: L("Which device?")))
        for (i, d) in devices.enumerated() {
            let item = NSMenuItem(title: "\(d.name) (\(d.connection))", action: #selector(pick(_:)), keyEquivalent: i < 9 ? "\(i + 1)" : "")
            item.keyEquivalentModifierMask = []
            item.image = NSImage(systemSymbolName: d.isEmulator ? "desktopcomputer" : "iphone", accessibilityDescription: nil)
            item.target = self
            item.representedObject = d
            menu.addItem(item)
        }
        menu.popUp(positioning: menu.item(at: 1), at: NSEvent.mouseLocation, in: nil)
        if chosen != nil { hud.show(.working(L("Taking a screenshot…")), for: nil) }
        return chosen
    }

    @objc private func pick(_ sender: NSMenuItem) { chosen = sender.representedObject as? Device }

    // MARK: Меню

    private func setStatusItem(visible: Bool, icon: MenuBarIcon) {
        guard visible else {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }
        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
        }
        statusItem?.button?.image = StatusIcon.make(icon)
        statusItem?.button?.toolTip = L("ADB Screenshot")
    }

    /// Меню значка и превью строятся заново при каждом показе, обновить нужно только остальное.
    private func languageChanged() {
        NSApp.mainMenu = makeMainMenu()
        setStatusItem(visible: settings.showMenuBarIcon, icon: settings.menuBarIcon)
        settingsWindow.languageChanged()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let shot = add(menu, L("Take ADB Screenshot"), #selector(takeScreenshot))
        if let shortcut = settings.shortcut, let key = Shortcut.character(for: shortcut.keyCode) {
            shot.keyEquivalent = key
            shot.keyEquivalentModifierMask = shortcut.flags
        }
        add(menu, L("Open Screenshots Folder"), #selector(openFolder))
        menu.addItem(.separator())
        add(menu, L("Settings…"), #selector(openSettings), key: ",")
        menu.addItem(.separator())
        add(menu, L("Quit"), #selector(quit), key: "q")
    }

    private func makeContextMenu(hasShot: Bool) -> NSMenu {
        let menu = NSMenu()
        if hasShot {
            add(menu, L("Open"), #selector(openLastShot))
            if lastShot?.file != nil { add(menu, L("Show in Finder"), #selector(revealLastShot)) }
            menu.addItem(.separator())
        }
        add(menu, L("Settings…"), #selector(openSettings))
        add(menu, L("Quit"), #selector(quit))
        return menu
    }

    /// Строка меню у фонового приложения не видна, но без неё в окне настроек не работают ⌘W и ⌘Q.
    private func makeMainMenu() -> NSMenu {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let submenu = NSMenu()
        submenu.addItem(withTitle: L("Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        add(submenu, L("Quit"), #selector(quit), key: "q")
        appItem.submenu = submenu
        main.addItem(appItem)
        // Без этих пунктов в поле адреса не работают ⌘V, ⌘C, ⌘X, ⌘A и ⌘Z.
        let editItem = NSMenuItem()
        let edit = NSMenu(title: L("Edit"))
        edit.addItem(withTitle: L("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        return main
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func takeScreenshot() { capture(from: "menu") }
    @objc private func openSettings() { settingsWindow.show() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func openFolder() {
        try? FileManager.default.createDirectory(at: settings.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(settings.folder)
    }

    @objc private func openLastShot() {
        if let url = lastShotFile() { NSWorkspace.shared.open(url) }
    }

    /// Файл последнего снимка. Если сохранение выключено или файл уже убрали, создаётся временный: его потом удалит macOS.
    private func lastShotFile() -> URL? {
        guard let shot = lastShot else { return nil }
        if let url = [shot.file, temporaryShot].compactMap({ $0 }).first(where: { FileManager.default.fileExists(atPath: $0.path) }) { return url }
        temporaryShot = try? ShotFile.save(shot.png, deviceName: shot.device, in: FileManager.default.temporaryDirectory, date: shot.date)
        return temporaryShot
    }

    @objc private func revealLastShot() {
        if let url = lastShot?.file { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }
}
