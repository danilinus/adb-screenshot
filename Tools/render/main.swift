import AppKit
import SwiftUI

// Рисует картинки для README из настоящих окон приложения, но с выдуманным снимком.
// Запускается через Tools/render/run.sh.
let out = CommandLine.arguments[1]
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

let sample = NSImage(size: NSSize(width: 1080, height: 2400), flipped: false) { r in
    NSGradient(colors: [NSColor(srgbRed: 0.05, green: 0.30, blue: 0.27, alpha: 1), NSColor(srgbRed: 0.20, green: 0.72, blue: 0.50, alpha: 1)])!.draw(in: r, angle: 70)
    func text(_ s: String, _ size: CGFloat, _ y: CGFloat, _ w: NSFont.Weight) {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: w), .foregroundColor: NSColor.white])
        a.draw(at: NSPoint(x: (r.width - a.size().width) / 2, y: y))
    }
    text("12:30", 300, 1650, .light)
    text("Android", 80, 1560, .regular)
    let tints: [NSColor] = [.systemYellow, .systemBlue, .systemPink, .systemOrange, .systemPurple, .white, .systemTeal, .systemRed]
    for i in 0..<8 {
        tints[i].withAlphaComponent(0.92).setFill()
        NSBezierPath(ovalIn: NSRect(x: 105 + CGFloat(i % 4) * 235, y: 440 - CGFloat(i / 4) * 240, width: 165, height: 165)).fill()
    }
    return true
}

func snapshot(_ view: NSView, _ name: String, cornerRadius: CGFloat = 0) {
    view.layoutSubtreeIfNeeded()
    let b = view.bounds
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(b.width * 2), pixelsHigh: Int(b.height * 2), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = b.size
    view.cacheDisplay(in: b, to: rep)
    let image = NSImage(size: b.size, flipped: false) { r in
        NSBezierPath(roundedRect: r, xRadius: cornerRadius, yRadius: cornerRadius).addClip()
        return rep.draw(in: r)
    }
    let clipped = rep.copy() as! NSBitmapImageRep
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: clipped)
    NSColor.clear.set()
    b.fill(using: .copy)
    image.draw(in: b)
    NSGraphicsContext.restoreGraphicsState()
    try! clipped.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

let suite = "adb-screenshot-render"
let settings = Settings(store: UserDefaults(suiteName: suite)!)
let hud = NSHostingView(rootView: HUDView(state: .done(image: sample, device: "Pixel 9", saved: "-", warning: nil)))
hud.frame.size = hud.fittingSize
let window = SettingsWindow.make(settings: settings)
let carrier = NSWindow(contentRect: hud.frame, styleMask: .borderless, backing: .buffered, defer: false)
carrier.isOpaque = false
carrier.backgroundColor = .clear
carrier.contentView = hud
for w in [window, carrier] {
    w.appearance = NSAppearance(named: .aqua)
    w.setFrameOrigin(NSPoint(x: -5000, y: -5000))
    w.orderBack(nil)
}
DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
    snapshot(hud, "preview")
    snapshot(window.contentView!.superview!, "settings", cornerRadius: 10)
    UserDefaults.standard.removePersistentDomain(forName: suite)
    exit(0)
}
app.run()
