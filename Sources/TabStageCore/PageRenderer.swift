import Foundation
import ImageIO
import PDFKit
import CoreImage

public enum Paper: Int, CaseIterable, Sendable {
    case white = 1, warm, night

    public var title: String {
        switch self {
        case .white: "纯白原谱"
        case .warm: "护眼暖纸"
        case .night: "暗夜反色"
        }
    }

    public var rgb: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .white: (1, 1, 1)
        case .warm: (246 / 255, 241 / 255, 227 / 255)
        case .night: (32 / 255, 34 / 255, 38 / 255)
        }
    }
}

public actor PageRenderer {
    public static let shared = PageRenderer()
    private let ci = CIContext(options: [.workingColorSpace: Bitmap.rgb, .cacheIntermediates: false])
    private var crops: [UUID: CGRect] = [:]
    private let cache = NSCache<NSString, CGImage>()

    public init() { cache.totalCostLimit = 192 * 1024 * 1024 }

    public func render(page: ScorePage, url: URL, points: CGSize, scale: CGFloat,
                       crop: Bool, paper: Paper) throws -> CGImage {
        try Task.checkCancellation()
        let w = Int((points.width * scale).rounded()), h = Int((points.height * scale).rounded())
        guard w > 0, h > 0 else { throw ScoreError.render }
        let key = "\(page.id)-\(page.turns)-\(w)x\(h)-\(crop)-\(paper.rawValue)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let target = page.turns.isMultiple(of: 2) ? CGSize(width: w, height: h) : CGSize(width: h, height: w)
        let image = try autoreleasepool {
            let raw: CGImage
            if let index = page.pdfIndex {
                guard let pdf = PDFDocument(url: url), let sheet = pdf.page(at: index) else { throw ScoreError.render }
                raw = try renderPDF(sheet, id: page.id, target: target, crop: crop)
            } else {
                raw = try renderImage(url, id: page.id, target: target, crop: crop)
            }
            try Task.checkCancellation()
            return try finish(raw, turns: page.turns, paper: paper)
        }
        cache.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }

    private func renderImage(_ url: URL, id: UUID, target: CGSize, crop: Bool) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { throw ScoreError.render }
        let limit = crop ? 9000 : min(9000, Int(max(target.width, target.height)))
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: limit,
                                        kCGImageSourceShouldCacheImmediately: true]
        guard let original = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ScoreError.render
        }
        var input = original
        if crop {
            if crops[id] == nil { crops[id] = try WhitespaceCropper.bounds(of: original) }
            guard let bounds = crops[id], let trimmed = original.cropping(to: bounds) else { throw ScoreError.render }
            input = trimmed
        }
        let size = CGSize(width: input.width, height: input.height)
        let ctx = try fittedContext(for: size, target: target)
        ctx.draw(input, in: CGRect(origin: .zero, size: size))
        guard let image = ctx.makeImage() else { throw ScoreError.render }
        return image
    }

    private func fittedContext(for size: CGSize, target: CGSize) throws -> CGContext {
        guard size.width > 0, size.height > 0, size.width.isFinite, size.height.isFinite else { throw ScoreError.render }
        let ratio = min(target.width / size.width, target.height / size.height)
        let context = try Bitmap.context(width: max(1, Int((size.width * ratio).rounded())),
                                         height: max(1, Int((size.height * ratio).rounded())))
        context.scaleBy(x: CGFloat(context.width) / size.width, y: CGFloat(context.height) / size.height)
        return context
    }

    private func renderPDF(_ sheet: PDFPage, id: UUID, target: CGSize, crop: Bool) throws -> CGImage {
        let bounds = sheet.bounds(for: .cropBox)
        let size = sheet.rotation.isMultiple(of: 180) ? bounds.size : CGSize(width: bounds.height, height: bounds.width)
        var rect = CGRect(origin: .zero, size: size)
        if crop {
            if crops[id] == nil {
                let preview = try fittedContext(for: size, target: CGSize(width: 2400, height: 2400))
                sheet.draw(with: .cropBox, to: preview)
                guard let image = preview.makeImage() else { throw ScoreError.render }
                let ink = try WhitespaceCropper.bounds(of: image)
                let sx = size.width / CGFloat(image.width), sy = size.height / CGFloat(image.height)
                // Convert top-left raster bounds to PDF's bottom-left space.
                crops[id] = CGRect(x: ink.minX * sx, y: size.height - ink.maxY * sy,
                                   width: ink.width * sx, height: ink.height * sy)
            }
            if let content = crops[id] { rect = content }
        }
        // The preview establishes only the crop. Redraw the PDF at the actual backing resolution.
        let context = try fittedContext(for: rect.size, target: target)
        context.translateBy(x: -rect.minX, y: -rect.minY)
        sheet.draw(with: .cropBox, to: context)
        guard let image = context.makeImage() else { throw ScoreError.render }
        return image
    }

    private func finish(_ original: CGImage, turns: Int, paper: Paper) throws -> CGImage {
        if turns == 0 && paper == .white { return original }
        let rotations: [CGImagePropertyOrientation] = [.up, .right, .down, .left]
        var image = CIImage(cgImage: original).oriented(rotations[turns & 3])
        if paper != .white {
            let (r, g, b) = paper.rgb
            let bias: CGFloat = paper == .night ? 0.91 : 0
            image = image.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: r - bias, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: g - bias, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: b - bias, w: 0),
                "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 0)
            ])
        }
        guard let result = ci.createCGImage(image, from: image.extent, format: .RGBA8,
                                             colorSpace: Bitmap.rgb) else { throw ScoreError.render }
        return result
    }
}
