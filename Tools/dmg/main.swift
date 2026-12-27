import AppKit

// Фон окна DMG: стрелка от приложения к «Программам». Аргументы: файл и масштаб.
// Фон светлый: поверх картинки Finder пишет подписи чёрным и в тёмной теме.
let scale = CGFloat(Double(CommandLine.arguments[2])!)
let size = NSSize(width: 600, height: 380)
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = size
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let rect = NSRect(origin: .zero, size: size)
func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }

NSGradient(starting: rgb(0.80, 0.93, 0.85), ending: rgb(0.95, 0.99, 0.96))!.draw(in: rect, angle: 70)
NSGradient(starting: rgb(1, 1, 1, 0.7), ending: rgb(1, 1, 1, 0))!
    .draw(fromCenter: NSPoint(x: 300, y: 230), radius: 0, toCenter: NSPoint(x: 300, y: 230), radius: 300, options: [])

// Значки стоят на высоте 165 pt от верха, это y = 215.
let arrow = NSBezierPath()
arrow.lineWidth = 7
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
arrow.move(to: NSPoint(x: 262, y: 215))
arrow.line(to: NSPoint(x: 336, y: 215))
arrow.move(to: NSPoint(x: 312, y: 239))
arrow.line(to: NSPoint(x: 337, y: 215))
arrow.line(to: NSPoint(x: 312, y: 191))
rgb(0.09, 0.62, 0.38).setStroke()
arrow.stroke()

func text(_ s: String, _ pt: CGFloat, _ weight: NSFont.Weight, _ alpha: CGFloat, _ y: CGFloat) {
    let t = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: pt, weight: weight), .foregroundColor: rgb(0.04, 0.24, 0.16, alpha)])
    t.draw(at: NSPoint(x: (size.width - t.size().width) / 2, y: y))
}
text("Перетащите приложение в папку «Программы»", 15, .semibold, 1, 58)
text("Drag the app to the Applications folder", 13, .regular, 0.75, 36)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
