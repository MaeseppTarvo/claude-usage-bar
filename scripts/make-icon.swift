// Draws the app icon: a usage gauge with a little starburst as the needle hub.
//
//   swift scripts/make-icon.swift <output-dir>
//
// Writes <output-dir>/AppIcon.iconset, which iconutil turns into an .icns file.
import AppKit

let cream = color(0xFFF6EE)
let darkBrown = color(0x3B1D12)

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func point(_ center: CGPoint, angle: CGFloat, radius: CGFloat) -> CGPoint {
    CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
}

// Everything is drawn on a 1024x1024 canvas and scaled down for the smaller sizes.
func renderIcon(pixels: Int) -> Data {
    let ctx = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    drawBackground(ctx)
    drawGauge(ctx, center: CGPoint(x: 512, y: 470), radius: 270, level: 0.68)
    drawPercentSign(ctx)

    let bitmap = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return bitmap.representation(using: .png, properties: [:])!
}

func drawBackground(_ ctx: CGContext) {
    // macOS icons sit on an 824px rounded square inside the 1024px canvas
    let tile = CGPath(
        roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
        cornerWidth: 185, cornerHeight: 185, transform: nil
    )

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: color(0x000000, alpha: 0.35))
    ctx.addPath(tile)
    ctx.setFillColor(color(0xC96442))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    let gradient = CGGradient(
        colorsSpace: nil,
        colors: [color(0xE8906C), color(0xD97757), color(0xA9502F)] as CFArray,
        locations: [0, 0.45, 1]
    )!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.restoreGState()
}

func drawGauge(_ ctx: CGContext, center: CGPoint, radius: CGFloat, level: CGFloat) {
    // The dial runs clockwise from bottom left (225°) to bottom right (-45°)
    let startAngle = CGFloat.pi * 1.25
    let sweep = CGFloat.pi * 1.5
    func angle(at fraction: CGFloat) -> CGFloat { startAngle - sweep * fraction }

    func arc(from: CGFloat, to: CGFloat, color: CGColor) {
        ctx.setLineCap(.round)
        ctx.setLineWidth(64)
        ctx.setStrokeColor(color)
        ctx.addArc(center: center, radius: radius, startAngle: angle(at: from), endAngle: angle(at: to), clockwise: true)
        ctx.strokePath()
    }

    arc(from: 0, to: 1, color: color(0xFFFFFF, alpha: 0.22))
    arc(from: 0, to: level, color: cream)
    arc(from: 0.86, to: 1, color: color(0x8E2A14, alpha: 0.9))

    // Tick marks, longer every 50%
    for i in 0...10 {
        let isMajor = i % 5 == 0
        let a = angle(at: CGFloat(i) / 10)
        ctx.setLineWidth(isMajor ? 16 : 10)
        ctx.setStrokeColor(color(0xFFF6EE, alpha: isMajor ? 0.9 : 0.55))
        ctx.move(to: point(center, angle: a, radius: radius - 62))
        ctx.addLine(to: point(center, angle: a, radius: radius - (isMajor ? 118 : 92)))
        ctx.strokePath()
    }

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: color(0x000000, alpha: 0.3))

    // Needle
    let needleAngle = angle(at: level)
    let side = needleAngle + .pi / 2
    ctx.move(to: point(center, angle: needleAngle, radius: radius - 40))
    ctx.addLine(to: point(center, angle: side, radius: 26))
    ctx.addLine(to: point(center, angle: side + .pi, radius: 26))
    ctx.closePath()
    ctx.setFillColor(darkBrown)
    ctx.fillPath()

    // Starburst hub, alternating long and short rays
    ctx.setLineCap(.round)
    ctx.setStrokeColor(darkBrown)
    for i in 0..<8 {
        let isLong = i % 2 == 0
        ctx.setLineWidth(isLong ? 26 : 20)
        ctx.move(to: center)
        ctx.addLine(to: point(center, angle: CGFloat(i) * .pi / 4 + .pi / 8, radius: isLong ? 104 : 80))
        ctx.strokePath()
    }
    ctx.fillEllipse(in: CGRect(x: center.x - 42, y: center.y - 42, width: 84, height: 84))
    ctx.restoreGState()

    ctx.setFillColor(cream)
    ctx.fillEllipse(in: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32))
}

func drawPercentSign(_ ctx: CGContext) {
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    let text = "%" as NSString
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 120, weight: .heavy),
        .foregroundColor: NSColor(cgColor: cream)!,
    ]
    let size = text.size(withAttributes: attributes)
    text.draw(at: CGPoint(x: 512 - size.width / 2, y: 150), withAttributes: attributes)
}

guard CommandLine.arguments.count > 1 else {
    print("usage: swift make-icon.swift <output-dir>")
    exit(1)
}

let iconset = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

for size in [16, 32, 128, 256, 512] {
    try renderIcon(pixels: size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try renderIcon(pixels: size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
