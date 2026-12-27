import AppKit
import CoreImage

// Рисует иконку: стеклянный телефон в рамке видоискателя на зелёной плитке.
// Аргумент: папка .iconset.
let size = 1024
let full = CGRect(x: 0, y: 0, width: size, height: size)
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ci = CIContext(options: [.workingColorSpace: space])

func color(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
func layer(_ px: Int = size, _ draw: (CGContext) -> Void) -> CGImage {
    let c = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    draw(c)
    return c.makeImage()!
}
func blurred(_ radius: Double, _ draw: (CGContext) -> Void) -> CGImage {
    let out = CIImage(cgImage: layer(size, draw)).applyingGaussianBlur(sigma: radius).cropped(to: full)
    return ci.createCGImage(out, from: full, format: .RGBA8, colorSpace: space)!
}
/// Прямоугольник с непрерывной кривизной углов, как у системных иконок.
func squircle(_ r: CGRect, _ radius: CGFloat) -> CGPath {
    let p = CGMutablePath()
    let k = radius * 1.28, m = radius * 0.42 // начало скругления и вынос опорных точек
    p.move(to: CGPoint(x: r.minX + k, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX - k, y: r.minY))
    p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + k), control1: CGPoint(x: r.maxX - m, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + m))
    p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - k))
    p.addCurve(to: CGPoint(x: r.maxX - k, y: r.maxY), control1: CGPoint(x: r.maxX, y: r.maxY - m), control2: CGPoint(x: r.maxX - m, y: r.maxY))
    p.addLine(to: CGPoint(x: r.minX + k, y: r.maxY))
    p.addCurve(to: CGPoint(x: r.minX, y: r.maxY - k), control1: CGPoint(x: r.minX + m, y: r.maxY), control2: CGPoint(x: r.minX, y: r.maxY - m))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY + k))
    p.addCurve(to: CGPoint(x: r.minX + k, y: r.minY), control1: CGPoint(x: r.minX, y: r.minY + m), control2: CGPoint(x: r.minX + m, y: r.minY))
    p.closeSubpath()
    return p
}
extension CGContext {
    func fill(_ path: CGPath, _ c: CGColor) { addPath(path); setFillColor(c); fillPath() }
    func stroke(_ path: CGPath, _ c: CGColor, _ width: CGFloat) { addPath(path); setStrokeColor(c); setLineWidth(width); strokePath() }
    func clipped(_ path: CGPath, _ body: () -> Void) { saveGState(); addPath(path); clip(); body(); restoreGState() }
    func linear(_ stops: [(CGFloat, CGColor)], _ a: CGPoint, _ b: CGPoint) {
        let g = CGGradient(colorsSpace: space, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
        drawLinearGradient(g, start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    func glow(_ c: CGColor, _ center: CGPoint, _ radius: CGFloat) {
        let g = CGGradient(colorsSpace: space, colors: [c, c.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
        drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }
    func image(_ i: CGImage) { draw(i, in: full) }
}

let tile = squircle(CGRect(x: 100, y: 100, width: 824, height: 824), 174)
let body = squircle(CGRect(x: 346, y: 216, width: 332, height: 592), 74)
let screen = squircle(CGRect(x: 380, y: 250, width: 264, height: 524), 46)

let corners = CGMutablePath()
let a: CGFloat = 214, b: CGFloat = 810, arm: CGFloat = 122, bend: CGFloat = 54
for (x, y, dx, dy) in [(a, a, 1, 1), (b, a, -1, 1), (a, b, 1, -1), (b, b, -1, -1)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
    corners.move(to: CGPoint(x: x + dx * arm, y: y))
    corners.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x, y: y + dy * arm), radius: bend)
    corners.addLine(to: CGPoint(x: x, y: y + dy * arm))
}
let tubes = corners.copy(strokingWithWidth: 50, lineCap: .round, lineJoin: .round, miterLimit: 1)

/// Матовое стекло: светлая полупрозрачная заливка, свечение по кромке и тонкий блик сверху.
func glass(_ c: CGContext, _ path: CGPath, rim: CGFloat, glowRadius: Double) {
    c.clipped(path) {
        c.linear([(0, color(0xE4FFDC, 0.88)), (0.5, color(0xA9F5BD, 0.72)), (1, color(0x74E9A0, 0.66))],
                 CGPoint(x: 300, y: 830), CGPoint(x: 700, y: 200))
        c.image(blurred(glowRadius) { $0.stroke(path, color(0xFFFFFF, 0.95), rim) })
    }
    c.clipped(path) { c.stroke(path, color(0xF8FFF2, 0.85), 5) }
}

let master = layer { c in
    // Плитка
    c.image(blurred(12) { $0.translateBy(x: 0, y: -8); $0.fill(tile, color(0x0A3B22, 0.34)) })
    c.clipped(tile) {
        c.linear([(0, color(0x67EE88)), (0.45, color(0x2FD673)), (1, color(0x05A45C))], CGPoint(x: 850, y: 900), CGPoint(x: 210, y: 130))
        c.glow(color(0xB4FF8F, 0.55), CGPoint(x: 840, y: 850), 520)
        c.glow(color(0x008A55, 0.60), CGPoint(x: 260, y: 270), 470)
        c.glow(color(0x4BEA8A, 0.55), CGPoint(x: 700, y: 110), 330)
        c.image(blurred(9) { $0.stroke(tile, color(0xD9FFC4, 0.95), 20) })
        c.stroke(tile, color(0xE6FFD8, 0.55), 4)

        // Цветная тень предметов
        c.image(blurred(34) { $0.translateBy(x: -14, y: -34); $0.fill(body, color(0x00593A, 0.75)) })
        c.image(blurred(14) { $0.translateBy(x: -5, y: -14); $0.fill(tubes, color(0x00593A, 0.50)) })
    }

    // Рамка видоискателя
    glass(c, tubes, rim: 14, glowRadius: 6)

    // Телефон
    glass(c, body, rim: 26, glowRadius: 11)
    c.clipped(screen) {
        c.linear([(0, color(0x04190F, 0.98)), (0.42, color(0x07301E, 0.95)), (0.78, color(0x0E7A4A, 0.62)), (1, color(0x5FE39A, 0.22))],
                 CGPoint(x: 512, y: 774), CGPoint(x: 512, y: 250))
        c.glow(color(0x3BE389, 0.30), CGPoint(x: 512, y: 300), 260)
        // Блик на экране
        let sheen = CGMutablePath()
        sheen.addLines(between: [CGPoint(x: 380, y: 774), CGPoint(x: 560, y: 774), CGPoint(x: 380, y: 430)])
        sheen.closeSubpath()
        c.clipped(sheen) {
            c.linear([(0, color(0xFFFFFF, 0.24)), (1, color(0xFFFFFF, 0.03))], CGPoint(x: 400, y: 780), CGPoint(x: 460, y: 500))
        }
        c.image(blurred(7) { $0.stroke(screen, color(0x001A0E, 0.50), 12) })
    }
    c.stroke(screen, color(0xEFFFE6, 0.60), 4)
    // Камера
    c.setFillColor(color(0xD8FFDF, 0.95))
    c.fillEllipse(in: CGRect(x: 496, y: 712, width: 32, height: 32))
}

let out = CommandLine.arguments[1]
try! FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func write(_ px: Int, _ name: String) {
    let scaled = px == size ? master : layer(px) { $0.draw(master, in: CGRect(x: 0, y: 0, width: px, height: px)) }
    try! NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}
for s in [16, 32, 128, 256, 512] {
    write(s, "icon_\(s)x\(s)")
    write(s * 2, "icon_\(s)x\(s)@2x")
}
