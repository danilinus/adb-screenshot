import AppKit
import CoreText

/// Значок строки меню: рамка видоискателя с буквами ADB. Шаблонный, цвет подбирает система.
enum StatusIcon {
    private static let size = NSSize(width: 32, height: 18)
    private static let line: CGFloat = 1.5
    private static let arm: CGFloat = 5
    private static let bend: CGFloat = 3

    static func make() -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setStrokeColor(.black)
            c.setFillColor(.black)
            c.setLineWidth(line)
            c.setLineCap(.round)

            let frame = rect.insetBy(dx: line / 2 + 0.25, dy: line / 2 + 0.75)
            for (x, dx) in [(frame.minX, CGFloat(1)), (frame.maxX, -1)] {
                for (y, dy) in [(frame.minY, CGFloat(1)), (frame.maxY, -1)] {
                    c.move(to: CGPoint(x: x + dx * arm, y: y))
                    c.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + dy * arm), radius: bend)
                    c.addLine(to: CGPoint(x: x, y: y + dy * arm))
                }
            }
            c.strokePath()

            // Центрируем контур самих букв: метрики строки округляются и сдвигают текст.
            let letters = outline("ADB")
            let box = letters.boundingBoxOfPath
            c.translateBy(x: rect.midX - box.midX, y: rect.midY - box.midY)
            c.addPath(letters)
            c.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ADB Screenshot"
        return image
    }

    private static func outline(_ text: String) -> CGPath {
        let base = NSFont.systemFont(ofSize: 9, weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 9) } ?? base
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: 0.3]))
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: n), positions = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &positions)
            for i in 0..<n {
                if let g = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    path.addPath(g, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
                }
            }
        }
        return path
    }
}
