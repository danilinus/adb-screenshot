import AppKit
import Carbon.HIToolbox

struct Shortcut: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32 // маска Carbon

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(optionKey | shiftKey))

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// nil, если сочетание не годится для глобального: нужен ⌘, ⌥ или ⌃ либо функциональная клавиша.
    init?(event: NSEvent) {
        var m = 0
        if event.modifierFlags.contains(.command) { m |= cmdKey }
        if event.modifierFlags.contains(.option) { m |= optionKey }
        if event.modifierFlags.contains(.control) { m |= controlKey }
        if event.modifierFlags.contains(.shift) { m |= shiftKey }
        let code = Int(event.keyCode)
        guard m & (cmdKey | optionKey | controlKey) != 0 || Self.functionKeys[code] != nil else { return nil }
        self.init(keyCode: UInt32(code), modifiers: UInt32(m))
    }

    var flags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []
        let m = Int(modifiers)
        if m & cmdKey != 0 { f.insert(.command) }
        if m & optionKey != 0 { f.insert(.option) }
        if m & controlKey != 0 { f.insert(.control) }
        if m & shiftKey != 0 { f.insert(.shift) }
        return f
    }

    var label: String {
        let f = flags
        return (f.contains(.control) ? "⌃" : "") + (f.contains(.option) ? "⌥" : "")
            + (f.contains(.shift) ? "⇧" : "") + (f.contains(.command) ? "⌘" : "") + keyName
    }

    var keyName: String {
        let code = Int(keyCode)
        return Self.functionKeys[code] ?? Self.specialKeys[code] ?? Self.character(for: keyCode)?.uppercased() ?? "#\(code)"
    }

    /// Символ клавиши в латинской раскладке, чтобы подпись не зависела от текущего языка ввода.
    static func character(for keyCode: UInt32) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        var dead: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 4)
        var length = 0
        let status = data.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                           UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, chars.count, &length, &chars)
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: chars, count: length)
    }

    private static let functionKeys: [Int: String] = {
        let codes = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12,
                     kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20]
        return Dictionary(uniqueKeysWithValues: codes.enumerated().map { ($1, "F\($0 + 1)") })
    }()

    private static let specialKeys: [Int: String] = [
        kVK_Space: "␣", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]
}

final class HotKeyCenter {
    static let shared = HotKeyCenter()
    var onPress: (() -> Void)?
    private var ref: EventHotKeyRef?
    private var handlerInstalled = false
    private var temporaryRefs: [EventHotKeyRef] = []
    private var onReturn: (() -> Void)?
    private var onEscape: (() -> Void)?

    @discardableResult
    func register(_ shortcut: Shortcut?) -> Bool {
        unregister()
        guard let shortcut else { return true }
        installHandler()
        let id = EventHotKeyID(signature: OSType(0x41444253), id: 1) // "ADBS"
        return RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr
    }

    func unregister() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
    }

    /// Временно перехватывает Enter и Esc, пока на экране уведомление с кнопкой.
    /// Остальные клавиши по-прежнему получает программа пользователя.
    func captureKeys(onReturn: @escaping () -> Void, onEscape: @escaping () -> Void) {
        releaseKeys()
        self.onReturn = onReturn
        self.onEscape = onEscape
        installHandler()
        for (key, number) in [(kVK_Return, 2), (kVK_ANSI_KeypadEnter, 2), (kVK_Escape, 3)] {
            var ref: EventHotKeyRef?
            let id = EventHotKeyID(signature: OSType(0x41444253), id: UInt32(number))
            if RegisterEventHotKey(UInt32(key), 0, id, GetApplicationEventTarget(), 0, &ref) == noErr, let ref { temporaryRefs.append(ref) }
        }
    }

    func releaseKeys() {
        temporaryRefs.forEach { UnregisterEventHotKey($0) }
        temporaryRefs = []
        onReturn = nil
        onEscape = nil
    }

    private func pressed(_ id: UInt32) {
        switch id {
        case 2: onReturn?()
        case 3: onEscape?()
        default: onPress?()
        }
    }

    private func installHandler() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let number = id.id
            DispatchQueue.main.async { HotKeyCenter.shared.pressed(number) }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
