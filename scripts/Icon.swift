import AppKit

// Vector artwork in a 1024-point coordinate system, rasterized at every iconset size.
func drawIcon() {
    let teal = NSColor(srgbRed: 0.025, green: 0.30, blue: 0.31, alpha: 1)
    let mint = NSColor(srgbRed: 0.16, green: 0.80, blue: 0.68, alpha: 1)
    let paper = NSColor(srgbRed: 1, green: 0.982, blue: 0.91, alpha: 1)
    let outer = NSBezierPath(roundedRect: NSRect(x: 87, y: 88, width: 850, height: 850),
                             xRadius: 195, yRadius: 195)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.26)
    shadow.shadowOffset = NSSize(width: 0, height: -18)
    shadow.shadowBlurRadius = 24
    shadow.set()
    teal.setFill()
    outer.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: teal, ending: mint)!.draw(in: outer, angle: 66)
    NSColor.white.withAlphaComponent(0.28).setStroke()
    outer.lineWidth = 5
    outer.stroke()

    for side in [-1.0, 1.0] {
        NSGraphicsContext.saveGraphicsState()
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.translateBy(x: 512 + 140 * side, y: 512)
        ctx.rotate(by: -side * 0.095)
        paper.setFill()
        NSBezierPath(roundedRect: NSRect(x: -145, y: -242, width: 290, height: 484),
                     xRadius: 42, yRadius: 42).fill()
        teal.withAlphaComponent(0.28).setFill()
        for i in 0..<6 {
            NSBezierPath(roundedRect: NSRect(x: -103, y: -90 + 32 * i, width: 206, height: 11),
                         xRadius: 5, yRadius: 5).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
    }
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.translateBy(x: 516, y: 500)
    ctx.rotate(by: -.pi / 5)
    let guitar = NSBezierPath()
    guitar.move(to: NSPoint(x: 0, y: -255))
    for s in [1.0, -1.0] {
        if s < 0 { guitar.move(to: NSPoint(x: 0, y: -255)) }
        guitar.curve(to: NSPoint(x: 132 * s, y: -84), controlPoint1: NSPoint(x: 130 * s, y: -255),
                     controlPoint2: NSPoint(x: 174 * s, y: -151))
        guitar.curve(to: NSPoint(x: 104 * s, y: 26), controlPoint1: NSPoint(x: 91 * s, y: -19),
                     controlPoint2: NSPoint(x: 104 * s, y: -28))
        guitar.curve(to: NSPoint(x: 0, y: 129), controlPoint1: NSPoint(x: 106 * s, y: 92),
                     controlPoint2: NSPoint(x: 59 * s, y: 129))
    }
    teal.setFill()
    guitar.fill()
    NSBezierPath(roundedRect: NSRect(x: -25, y: 62, width: 50, height: 228), xRadius: 12, yRadius: 12).fill()
    NSBezierPath(roundedRect: NSRect(x: -37, y: 245, width: 74, height: 103), xRadius: 20, yRadius: 20).fill()
    paper.setFill()
    NSBezierPath(ovalIn: NSRect(x: -52, y: -66, width: 104, height: 104)).fill()
    NSBezierPath(roundedRect: NSRect(x: -66, y: -157, width: 132, height: 20), xRadius: 9, yRadius: 9).fill()
}

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                      samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = graphics
        graphics.cgContext.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)
        drawIcon()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: directory.appending(path: name))
    }
}
