import AppKit
import SwiftUI

enum HUDState {
    case working
    case done(image: NSImage, device: String, saved: String?, warning: String?)
    case failed(title: String, detail: String)
}

struct HUDView: View {
    let state: HUDState

    var body: some View {
        content
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.28), radius: 12, y: 5))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
            .padding(22)
            .fixedSize()
    }

    private func thumb(_ image: NSImage) -> CGSize {
        let k = min(260 / max(image.size.width, 1), 260 / max(image.size.height, 1))
        return CGSize(width: image.size.width * k, height: image.size.height * k)
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .working:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(L("Taking a screenshot…")).font(.system(size: 13, weight: .medium))
            }
        case let .done(image, device, saved, warning):
            VStack(spacing: 10) {
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: thumb(image).width, height: thumb(image).height)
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
        case let .failed(title, detail):
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 20)).foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private final class ClickView: NSHostingView<HUDView> {
    var onClick: (() -> Void)?
    var contextMenu: NSMenu?
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    override func rightMouseDown(with event: NSEvent) {
        if let contextMenu { NSMenu.popUpContextMenu(contextMenu, with: event, for: self) }
    }
}

final class HUD {
    private let panel: NSPanel
    private var hideTimer: Timer?

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }

    func show(_ state: HUDState, for seconds: TimeInterval?, menu: NSMenu? = nil, onClick: (() -> Void)? = nil) {
        hideTimer?.invalidate()
        let view = ClickView(rootView: HUDView(state: state))
        view.contextMenu = menu
        view.onClick = { [weak self] in onClick?(); self?.hide() }
        let size = view.fittingSize
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let target = NSRect(x: area.maxX - size.width, y: area.minY, width: size.width, height: size.height)

        panel.contentView = view
        panel.setFrame(target.offsetBy(dx: 0, dy: -14), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(target, display: true)
        }
        if let seconds {
            hideTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in self?.hide() }
        }
    }

    func hide() {
        hideTimer?.invalidate()
        hideTimer = nil
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, self.hideTimer == nil, self.panel.alphaValue == 0 else { return }
            self.panel.orderOut(nil)
        })
    }
}
