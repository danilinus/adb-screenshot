import AppKit

/// Значок строки меню: рамка видоискателя с буквами ADB. Шаблонный, цвет подбирает система.
enum StatusIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 31, height: 18), flipped: false) { rect in
            NSColor.black.setStroke()
            let frame = rect.insetBy(dx: 1.25, dy: 1.75)
            let arm: CGFloat = 5, bend: CGFloat = 2.75
            for (x, dx) in [(frame.minX, CGFloat(1)), (frame.maxX, -1)] {
                for (y, dy) in [(frame.minY, CGFloat(1)), (frame.maxY, -1)] {
                    let p = NSBezierPath()
                    p.lineWidth = 1.5
                    p.lineCapStyle = .round
                    p.move(to: NSPoint(x: x + dx * arm, y: y))
                    p.appendArc(from: NSPoint(x: x, y: y), to: NSPoint(x: x, y: y + dy * arm), radius: bend)
                    p.line(to: NSPoint(x: x, y: y + dy * arm))
                    p.stroke()
                }
            }
            let font = NSFont.systemFont(ofSize: 9.5, weight: .heavy)
            let text = NSAttributedString(string: "ADB", attributes: [.font: font, .foregroundColor: NSColor.black])
            // По высоте центрируются сами прописные буквы, а не строка с выносными элементами.
            text.draw(at: NSPoint(x: rect.midX - text.size().width / 2, y: rect.midY - font.capHeight / 2 + font.descender))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ADB Screenshot"
        return image
    }
}
