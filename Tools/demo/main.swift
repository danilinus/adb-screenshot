import AppKit

// Рисует экраны выдуманных устройств: у каждого свой цвет и название.
func draw(_ file: String, _ title: String, _ note: String, _ size: NSSize, _ top: NSColor, _ bottom: NSColor) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let r = NSRect(origin: .zero, size: size)
    NSGradient(starting: bottom, ending: top)!.draw(in: r, angle: 90)
    func text(_ s: String, _ pt: CGFloat, _ y: CGFloat, _ w: NSFont.Weight) {
        let t = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: pt, weight: w), .foregroundColor: NSColor.white])
        t.draw(at: NSPoint(x: (r.width - t.size().width) / 2, y: y))
    }
    text(title, 130, r.midY, .bold)
    text(note, 70, r.midY - 120, .regular)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(CommandLine.arguments[1])/\(file).png"))
}
draw("pixel", "Pixel 9", "USB · демо", NSSize(width: 1080, height: 2424), .systemBlue, .systemIndigo)
draw("galaxy", "Galaxy S25", "Wi‑Fi · демо", NSSize(width: 1080, height: 2340), .systemOrange, .systemRed)
draw("emulator", "Эмулятор", "Pixel Tablet · демо", NSSize(width: 2560, height: 1600), .systemTeal, .systemGreen)
