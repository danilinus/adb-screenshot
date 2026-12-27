import AppKit
import CoreText

/// Значки строки меню. Все шаблонные: цвет подбирает система.
enum StatusIcon {
    private static let line: CGFloat = 1.5

    static func make(_ kind: MenuBarIcon) -> NSImage {
        let image: NSImage
        switch kind {
        case .framedLetters:
            image = draw(width: 32) { c, rect in
                strokeFrame(c, rect)
                fillLetters(c, rect, size: 9)
            }
        case .framedPhone:
            image = draw(width: 20) { c, rect in
                strokeFrame(c, rect)
                let phone = CGRect(x: rect.midX - 3.25, y: rect.midY - 5, width: 6.5, height: 10)
                c.addPath(CGPath(roundedRect: phone, cornerWidth: 1.75, cornerHeight: 1.75, transform: nil))
                c.addPath(CGPath(roundedRect: CGRect(x: phone.midX - 1, y: phone.minY + 1.25, width: 2, height: 1),
                                 cornerWidth: 0.5, cornerHeight: 0.5, transform: nil))
                c.fillPath(using: .evenOdd)
            }
        case .letters:
            image = draw(width: 28) { c, rect in fillLetters(c, rect, size: 12) }
        case .camera:
            image = draw(width: 20) { c, rect in
                strokeFrame(c, rect)
                // Корпус с выступом видоискателя, 9 × 7,5 pt, по центру рамки.
                let body = CGRect(x: rect.midX - 4.5, y: rect.midY - 3.75, width: 9, height: 6.5)
                let bump = CGRect(x: rect.midX - 2, y: body.maxY - 1.5, width: 4, height: 2.5)
                let shape = CGPath(roundedRect: body, cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)
                    .union(CGPath(roundedRect: bump, cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
                func lens(_ r: CGFloat) -> CGPath {
                    CGPath(ellipseIn: CGRect(x: body.midX - r, y: body.midY - r, width: r * 2, height: r * 2), transform: nil)
                }
                c.addPath(shape.subtracting(lens(2.1)).union(lens(1.1)))
                c.fillPath()
            }
        }
        image.isTemplate = true
        image.accessibilityDescription = kind.title
        return image
    }

    private static func draw(width: CGFloat, _ body: @escaping (CGContext, CGRect) -> Void) -> NSImage {
        NSImage(size: NSSize(width: width, height: 18), flipped: false) { rect in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.setStrokeColor(.black)
            c.setFillColor(.black)
            body(c, rect)
            return true
        }
    }

    /// Уголки видоискателя.
    private static func strokeFrame(_ c: CGContext, _ rect: CGRect) {
        let arm: CGFloat = 5, bend: CGFloat = 3
        let frame = rect.insetBy(dx: line / 2 + 0.25, dy: line / 2 + 0.75)
        for (x, dx) in [(frame.minX, CGFloat(1)), (frame.maxX, -1)] {
            for (y, dy) in [(frame.minY, CGFloat(1)), (frame.maxY, -1)] {
                c.move(to: CGPoint(x: x + dx * arm, y: y))
                c.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + dy * arm), radius: bend)
                c.addLine(to: CGPoint(x: x, y: y + dy * arm))
            }
        }
        c.setLineWidth(line)
        c.setLineCap(.round)
        c.strokePath()
    }

    /// Центрируем контур самих букв: метрики строки округляются и сдвигают текст.
    private static func fillLetters(_ c: CGContext, _ rect: CGRect, size: CGFloat) {
        let letters = outline("ADB", size: size)
        let box = letters.boundingBoxOfPath
        c.translateBy(x: rect.midX - box.midX, y: rect.midY - box.midY)
        c.addPath(letters)
        c.fillPath()
    }

    private static func outline(_ text: String, size: CGFloat) -> CGPath {
        let base = NSFont.systemFont(ofSize: size, weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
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
