import CoreGraphics
import Foundation

enum Bitmap {
    static let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

    static func context(width: Int, height: Int) throws -> CGContext {
        guard width > 0, height > 0, width <= 65536, height <= 65536,
              width * height <= 100_000_000,
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: width * 4, space: rgb,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                      CGBitmapInfo.byteOrder32Big.rawValue) else { throw ScoreError.render }
        ctx.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        return ctx
    }
}

public enum WhitespaceCropper {
    /// Coordinates use the image's top-left origin. Even a single non-paper pixel counts as ink.
    public static func bounds(of image: CGImage) throws -> CGRect {
        let w = image.width, h = image.height
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        let context = try Bitmap.context(width: w, height: h)
        context.draw(image, in: full)
        guard let data = context.data else { throw ScoreError.render }
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        var left = w, top = h, right = -1, bottom = -1
        for y in 0..<h {
            let row = bytes.advanced(by: context.bytesPerRow * y)
            for x in 0..<w {
                let offset = 4 * x
                if row[offset] < 247 || row[offset + 1] < 247 || row[offset + 2] < 247 {
                    left = min(left, x)
                    right = max(right, x)
                    top = min(top, y)
                    bottom = y
                }
            }
        }
        guard right >= left, bottom >= top else { return full }
        let ink = CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
        // Do not magnify an almost empty scan into a full-screen speck.
        guard ink.width > full.width * 0.10, ink.height > full.height * 0.10 else { return full }
        return ink.insetBy(dx: -ceil(full.width * 0.02), dy: -ceil(full.height * 0.02)).intersection(full)
    }
}
