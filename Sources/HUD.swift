import AppKit
import SwiftUI

enum HUDState {
    case working(String)
    case done(image: NSImage, device: String, saved: String?, warning: String?)
    case failed(title: String, detail: String, connect: (() -> Void)? = nil)
    case address(last: String, connect: (String) -> Void, cancel: () -> Void)

    /// Кнопки и поле ввода сами обрабатывают щелчки, остальное уведомление нажимается целиком.
    var hasControls: Bool {
        switch self {
        case let .failed(_, _, connect): connect != nil
        case .address: true
        default: false
        }
    }
}

/// Поле для IP-адреса телефона прямо в уведомлении.
private struct AddressForm: View {
    @State var text: String
    let connect: (String) -> Void
    let cancel: () -> Void
    @State private var network = LocalNetwork.prefix

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "wifi").foregroundStyle(.green)
                Text(L("Connection by IP"))
            }
            .font(.system(size: 13, weight: .semibold))
            AddressField(text: $text, network: network, submit: submit, cancel: cancel)
            Text(L("The address and port are shown on the phone under “Wireless debugging”. Without a port, 5555 is used."))
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L("Cancel"), action: cancel).keyboardShortcut(.cancelAction)
                Button(L("Connect"), action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(ADB.address(from: text) == nil)
            }
        }
        .frame(width: 270)
    }

    private func submit() {
        if ADB.address(from: text) != nil { connect(text) }
    }
}

/// Круглый крестик, как у уведомлений macOS.
private struct CloseButton: View {
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(hovered ? .primary : .secondary)
                .frame(width: 18, height: 18)
                .background(Circle().fill(Color.primary.opacity(hovered ? 0.2 : 0.1)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(L("Close"))
    }
}

struct HUDView: View {
    let state: HUDState
    var close: () -> Void = {}

    var body: some View {
        content
            .padding(Self.inset)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.28), radius: 12, y: 5))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
            .padding(Self.margin)
            .fixedSize()
    }

    /// Поле вокруг карточки, в котором помещается тень.
    static let margin: CGFloat = 22
    static let inset: CGFloat = 12

    static func thumb(_ image: NSImage) -> CGSize {
        let k = min(260 / max(image.size.width, 1), 260 / max(image.size.height, 1))
        return CGSize(width: image.size.width * k, height: image.size.height * k)
    }

    @ViewBuilder private var content: some View {
        switch state {
        case let .working(title):
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(title).font(.system(size: 13, weight: .medium))
            }
        case let .done(image, device, saved, warning):
            VStack(spacing: 10) {
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: Self.thumb(image).width, height: Self.thumb(image).height)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.primary.opacity(0.15)))
                VStack(spacing: 2) {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        Text(saved == nil ? L("Copied") : L("Copied and saved"))
                    }
                    .font(.system(size: 13, weight: .semibold))
                    Text(device).font(.system(size: 11)).foregroundStyle(.secondary)
                    if let warning { Text(warning).font(.system(size: 11)).foregroundStyle(.orange) }
                }
                .lineLimit(1)
            }
        case let .failed(title, detail, connect):
            HStack(alignment: connect == nil ? .center : .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 20)).foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                    if let connect {
                        Button(action: connect) {
                            HStack(spacing: 5) {
                                Text(L("Connect by IP"))
                                Image(systemName: "return").foregroundStyle(.secondary).accessibilityHidden(true)
                            }
                        }
                        .controlSize(.small).padding(.top, 5)
                    }
                }
                if connect != nil { CloseButton(action: close) }
            }
        case let .address(last, connect, cancel):
            AddressForm(text: last, connect: connect, cancel: cancel)
        }
    }
}

/// Отдельный объект, а не сам CardView: в новых SDK NSHostingView уже соответствует NSDraggingSource, в старых — нет.
private final class DragSource: NSObject, NSDraggingSource {
    var isActive = false
    var onEnd: ((_ dropped: Bool) -> Void)?

    /// Только копирование: иначе Finder переместил бы файл из папки со снимками.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        isActive = false
        onEnd?(!operation.isEmpty)
    }
}

private final class CardView: NSHostingView<HUDView> {
    var onClick: (() -> Void)?
    var contextMenu: NSMenu?
    /// Файл снимка создаётся, только когда его начали перетаскивать.
    var dragFile: (() -> URL?)?
    let drag = DragSource()
    private var pressed: NSEvent?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if rootView.state.hasControls { return super.mouseDown(with: event) }
        pressed = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard !rootView.state.hasControls else { return super.mouseDragged(with: event) }
        guard let start = pressed, case let .done(image, _, _, _) = rootView.state,
              hypot(event.locationInWindow.x - start.locationInWindow.x, event.locationInWindow.y - start.locationInWindow.y) > 3,
              let file = dragFile?() else { return }
        pressed = nil
        drag.isActive = true
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        let size = HUDView.thumb(image)
        let top = HUDView.margin + HUDView.inset
        item.setDraggingFrame(NSRect(x: (bounds.width - size.width) / 2, y: isFlipped ? top : bounds.height - top - size.height,
                                     width: size.width, height: size.height), contents: image)
        beginDraggingSession(with: [item], event: start, source: drag)
    }

    override func mouseUp(with event: NSEvent) {
        if rootView.state.hasControls { return super.mouseUp(with: event) }
        if pressed != nil { pressed = nil; onClick?() }
    }

    override func rightMouseDown(with event: NSEvent) {
        if let contextMenu { NSMenu.popUpContextMenu(contextMenu, with: event, for: self) }
    }
}

/// Окно уведомления берёт клавиатуру, только пока в нём есть поле ввода. Программа пользователя остаётся активной.
private final class CardPanel: NSPanel {
    var acceptsTyping = false
    override var canBecomeKey: Bool { acceptsTyping }

    /// Enter, которым открыли форму, могли ещё не отпустить: его повторы не должны сразу её отправить.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.isARepeat, event.keyCode == 36 || event.keyCode == 76 { return }
        super.sendEvent(event)
    }
}

final class HUD {
    private let panel: CardPanel
    private var hideTimer: Timer?
    private var shown = 0
    private var mouseAtShow = NSPoint.zero

    init() {
        panel = CardPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        // Форму с адресом закрываем, если пользователь ушёл в другую программу и за 3 секунды не вернулся.
        let center = NotificationCenter.default
        center.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            guard let self, self.panel.acceptsTyping else { return }
            self.hideTimer?.invalidate()
            self.hideTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in self?.hide() }
        }
        center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) { [weak self] _ in
            guard let self, self.panel.acceptsTyping else { return }
            self.hideTimer?.invalidate()
            self.hideTimer = nil
        }
    }

    func show(_ state: HUDState, for seconds: TimeInterval?, menu: NSMenu? = nil, dragFile: (() -> URL?)? = nil, onClick: (() -> Void)? = nil) {
        hideTimer?.invalidate()
        hideTimer = nil
        shown += 1
        HotKeyCenter.shared.releaseKeys()
        let view = CardView(rootView: HUDView(state: state, close: { [weak self] in self?.hide() }))
        view.contextMenu = menu
        view.dragFile = dragFile
        view.onClick = { [weak self] in onClick?(); self?.hide() }
        view.drag.onEnd = { [weak self, weak view] dropped in
            guard let self, self.panel.contentView === view else { return } // уже показано другое уведомление
            if dropped { self.hide() } else { self.scheduleHide(after: 2) }
        }
        let size = view.fittingSize
        let mouse = NSEvent.mouseLocation
        mouseAtShow = mouse
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let target = NSRect(x: area.maxX - size.width, y: area.minY, width: size.width, height: size.height)

        panel.acceptsTyping = false // это закрытие — не потеря фокуса
        if panel.isKeyWindow { panel.orderOut(nil) } // вернуть клавиатуру программе пользователя
        if case .address = state { panel.acceptsTyping = true }
        panel.contentView = view
        panel.setFrame(target.offsetBy(dx: 0, dy: -14), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        if panel.acceptsTyping { panel.makeKey() }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(target, display: true)
        }
        if case let .failed(_, _, connect?) = state {
            HotKeyCenter.shared.captureKeys(onReturn: connect, onEscape: { [weak self] in self?.hide() })
        }
        if let seconds { scheduleHide(after: seconds) }
    }

    /// Пока курсор на карточке или снимок перетаскивают, уведомление не исчезает.
    /// Если курсор просто стоял в этом углу, это не считается.
    private func scheduleHide(after seconds: TimeInterval) {
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self else { return }
            let mouse = NSEvent.mouseLocation
            let hovered = mouse != self.mouseAtShow && self.panel.frame.insetBy(dx: HUDView.margin, dy: HUDView.margin).contains(mouse)
            if hovered || (self.panel.contentView as? CardView)?.drag.isActive == true { self.scheduleHide(after: 1) } else { self.hide() }
        }
    }

    func hide() {
        HotKeyCenter.shared.releaseKeys()
        hideTimer?.invalidate()
        hideTimer = nil
        panel.acceptsTyping = false
        let current = shown
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, self.shown == current else { return }
            self.panel.orderOut(nil)
        })
    }
}
