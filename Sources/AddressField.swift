import AppKit
import SwiftUI

/// Правила ввода IP-адреса, отдельно от поля, чтобы их можно было проверить.
enum AddressInput {
    /// Пробел и запятая становятся точкой, а после четвёртого числа — двоеточием перед портом.
    /// Лишние точки и двоеточия пропускаются. `before` и `after` — текст слева и справа от места вставки.
    static func clean(_ input: String, before: String, after: String) -> String {
        // У вставленного из буфера пробелы и переводы строк по краям случайны.
        let text = input.count > 1 ? input.trimmingCharacters(in: .whitespacesAndNewlines) : input
        if (before + text).hasPrefix("[") { return text } // IPv6: там свои правила
        var result = ""
        for character in text {
            var c: Character = character == "," || character.isWhitespace ? "." : character
            let left = before + result
            if c == ".", isComplete(left) { c = ":" }
            if c == "." || c == ":", left.isEmpty || left.last == "." || left.contains(":") { continue }
            result.append(c)
        }
        if let last = result.last, last == "." || last == ":", after.first == last || last == ":" && after.contains(":") { result.removeLast() }
        return result
    }

    /// Что дописывает стрелка вправо: следующую часть адреса сети («192.» → «168.»), а после четвёртого числа двоеточие.
    static func completion(of text: String, network: String?) -> String? {
        if isComplete(text) { return ":" }
        guard let network, network.count > text.count, network.hasPrefix(text) else { return nil }
        let rest = network.dropFirst(text.count)
        return rest.firstIndex(of: ".").map { String(rest[...$0]) }
    }

    /// Введены все четыре числа, порта ещё нет.
    private static func isComplete(_ text: String) -> Bool {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 4 && parts.allSatisfy { UInt8($0) != nil }
    }
}

enum LocalNetwork {
    /// Общая для всей сети часть адреса этого Mac с точкой на конце, например «192.168.31.».
    static var prefix: String? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return nil }
        defer { freeifaddrs(list) }
        var found: [(name: String, prefix: String)] = []
        for item in sequence(first: list, next: { $0?.pointee.ifa_next }) {
            guard let i = item?.pointee else { break }
            let name = String(cString: i.ifa_name)
            // Только Wi‑Fi и Ethernet: у VPN (utun) своя сеть, телефона в ней нет.
            guard name.hasPrefix("en"), i.ifa_flags & UInt32(IFF_UP) != 0, i.ifa_flags & UInt32(IFF_RUNNING) != 0,
                  let address = i.ifa_addr, address.pointee.sa_family == UInt8(AF_INET), let mask = i.ifa_netmask else { continue }
            func number(_ p: UnsafeMutablePointer<sockaddr>) -> UInt32 {
                p.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            }
            if let prefix = prefix(address: number(address), mask: number(mask)) { found.append((name, prefix)) }
        }
        return found.min { $0.name.localizedStandardCompare($1.name) == .orderedAscending }?.prefix
    }

    /// Только те части адреса, которые маска закрывает целиком.
    static func prefix(address: UInt32, mask: UInt32) -> String? {
        if address >> 16 == 169 << 8 | 254 { return nil } // сеть не выдала адрес
        let parts = stride(from: 24, to: 0, by: -8).prefix { mask >> UInt32($0) & 255 == 255 }.map { "\(address >> UInt32($0) & 255)." }
        return parts.isEmpty ? nil : parts.joined()
    }
}

/// Поле адреса. Стрелка вправо в конце текста дописывает адрес сети по частям, затем двоеточие.
struct AddressField: NSViewRepresentable {
    @Binding var text: String
    let network: String?
    let submit: () -> Void
    let cancel: () -> Void

    final class Field: NSTextField {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in _ = self?.window?.makeFirstResponder(self) }
        }

        // Поле — делегат своего редактора, поэтому видит правку до того, как она попадёт в текст.
        @objc(textView:shouldChangeTextInRange:replacementString:)
        func textView(_ view: NSTextView, shouldChangeTextIn range: NSRange, replacementString: String?) -> Bool {
            guard let replacement = replacementString, !replacement.isEmpty, !view.hasMarkedText() else { return true }
            let text = view.string as NSString
            let clean = AddressInput.clean(replacement, before: text.substring(to: range.location), after: text.substring(from: NSMaxRange(range)))
            if clean == replacement { return true }
            if !clean.isEmpty { view.insertText(clean, replacementRange: range) }
            return false
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: AddressField
        init(_ parent: AddressField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            if let field = notification.object as? NSTextField { parent.text = field.stringValue }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.insertNewline(_:)): parent.submit()
            case #selector(NSResponder.cancelOperation(_:)): parent.cancel()
            case #selector(NSResponder.moveRight(_:)):
                let end = NSRange(location: (textView.string as NSString).length, length: 0)
                guard textView.selectedRange() == end,
                      let next = AddressInput.completion(of: textView.string, network: parent.network) else { return false }
                textView.insertText(next, replacementRange: end)
            default: return false
            }
            return true
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> Field {
        let field = Field(string: text)
        field.bezelStyle = .roundedBezel
        field.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        field.placeholderString = (network ?? "192.168.1.").split(separator: ".").joined(separator: ".")
            + String(repeating: ".5", count: 4 - (network ?? "192.168.1.").split(separator: ".").count) + ":5555"
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.isAutomaticTextCompletionEnabled = false
        field.setAccessibilityLabel(L("Connection by IP"))
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }
}
