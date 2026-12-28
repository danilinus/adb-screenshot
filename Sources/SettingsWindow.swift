import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutRecorder: View {
    @ObservedObject var settings: Settings
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button(action: { recording ? stop() : start() }) {
                Text(recording ? L("Press a shortcut…") : settings.shortcut?.label ?? L("Not set"))
                    .frame(minWidth: 130)
            }
            if settings.shortcut != nil && !recording {
                Button { settings.shortcut = nil; apply() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("Turn the shortcut off"))
                .accessibilityLabel(L("Turn the shortcut off"))
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stop() }
    }

    private func start() {
        recording = true
        HotKeyCenter.shared.unregister() // иначе текущее сочетание сработает вместо записи
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == kVK_Escape {
                stop()
            } else if let shortcut = Shortcut(event: event) {
                settings.shortcut = shortcut
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        guard recording else { return }
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        apply()
    }

    private func apply() { settings.shortcutFailed = !HotKeyCenter.shared.register(settings.shortcut) }
}

/// Подпись пункта с цветным значком, как в «Системных настройках».
struct RowLabel: View {
    let title: String
    let symbol: String
    let color: Color

    init(_ title: String, _ symbol: String, _ color: Color) {
        self.title = title
        self.symbol = symbol
        self.color = color
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 5.5, style: .continuous).fill(color.gradient))
                .accessibilityHidden(true)
            Text(title)
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section {
                LabeledContent { ShortcutRecorder(settings: settings) } label: { RowLabel(L("Keyboard shortcut"), "keyboard", .gray) }
            } footer: {
                if settings.shortcutFailed {
                    note(L("This shortcut is already used by another app.")).foregroundStyle(.orange)
                } else {
                    note(L("Click and press a new shortcut. If nothing happens, macOS already uses it. Esc cancels."))
                }
            }

            Section {
                Toggle(isOn: $settings.saveToFile) { RowLabel(L("Save screenshots to a folder"), "square.and.arrow.down", .green) }
                LabeledContent {
                    HStack {
                        Text((settings.folder.path as NSString).abbreviatingWithTildeInPath)
                            .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                            .help(settings.folder.path)
                        Button(L("Choose…"), action: chooseFolder)
                    }
                } label: {
                    RowLabel(L("Folder"), "folder.fill", .cyan)
                }
                .disabled(!settings.saveToFile)
            } footer: {
                note(L("Screenshots are always copied to the clipboard."))
            }

            Section {
                Toggle(isOn: $settings.includeEmulators) { RowLabel(L("Include emulators"), "desktopcomputer", .purple) }
            } footer: {
                note(L("When several devices are connected, a menu opens. The last used device comes first."))
            }

            Section {
                Toggle(isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin)) { RowLabel(L("Launch at login"), "power", .orange) }
                    .disabled(!LoginItem.isAvailable)
                Toggle(isOn: $settings.showMenuBarIcon) { RowLabel(L("Show icon in the menu bar"), "menubar.rectangle", .indigo) }
                Picker(selection: $settings.menuBarIcon) {
                    ForEach(MenuBarIcon.allCases) { Image(nsImage: StatusIcon.make($0)).accessibilityLabel($0.title) }
                } label: {
                    RowLabel(L("Icon"), "paintbrush.fill", .pink)
                }
                .pickerStyle(.segmented)
                .disabled(!settings.showMenuBarIcon)
                Picker(selection: $settings.language) {
                    Text(L("System default")).tag(String?.none)
                    Divider()
                    ForEach(Localization.available, id: \.code) { Text($0.name).tag(String?.some($0.code)) }
                } label: {
                    RowLabel(L("Language"), "globe", .blue)
                }
            } footer: {
                if !LoginItem.isAvailable {
                    note(L("Move the app to Applications to launch it at login."))
                } else if let loginError {
                    note(loginError).foregroundStyle(.orange)
                } else if !settings.showMenuBarIcon {
                    note(L("Without the icon, right-click the screenshot preview to open Settings."))
                }
            }

            HStack {
                Text("\(L("ADB Screenshot")) \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                    .foregroundStyle(.secondary)
                Spacer()
                Link("GitHub", destination: URL(string: "https://github.com/danilinus/adb-screenshot-macos")!)
            }
            .font(.callout)
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try LoginItem.enable() } else { try LoginItem.disable() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        launchAtLogin = LoginItem.isEnabled
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = settings.folder
        panel.prompt = L("Choose")
        if panel.runModal() == .OK, let url = panel.url { settings.folder = url }
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func show() {
        if window == nil {
            let w = Self.make(settings: .shared)
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.unhide(nil)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func languageChanged() { window?.title = L("ADB Screenshot Settings") }

    static func make(settings: Settings) -> NSWindow {
        let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings)))
        w.title = L("ADB Screenshot Settings")
        w.styleMask = [.titled, .closable]
        w.isReleasedWhenClosed = false
        return w
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        NSApp.hide(nil) // вернуть фокус предыдущей программе
    }
}
