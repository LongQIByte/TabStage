import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Testing
@testable import TabStageCore

private let resources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
private let sample = resources.appending(path: "Samples/Demo-Sunset-Arpeggio-G")

private func scratch() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

@Test func firstLaunchSeedsOnlyANewLibrary() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = ScoreLibraryStore(root: folder)
    #expect(try store.open(resources: folder).isEmpty)
    #expect(!store.hasIndex)
    let scores = try store.open(resources: resources)
    #expect(scores.count == 1)
    let demo = try #require(scores.first)
    #expect(demo.title == "Sunset Arpeggio")
    #expect(demo.pages.count == 3)
    for (index, page) in demo.pages.enumerated() {
        let source = sample.appending(path: "0\(index + 1).png")
        #expect(try Data(contentsOf: store.url(page, in: demo)) == Data(contentsOf: source))
    }
    #expect(try store.open(resources: resources) == scores)
    var ownScore = demo
    ownScore.title = "My score"
    try store.write([ownScore])
    #expect(try store.open(resources: resources) == [ownScore])
    try store.write([])
    #expect(try store.open(resources: resources).isEmpty)
}

@Test func damagedIndexIsNeverReplacedByDemo() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = ScoreLibraryStore(root: folder)
    let index = folder.appending(path: "Library.json")
    let invalid = Data("broken".utf8)
    try invalid.write(to: index)
    #expect(throws: DecodingError.self) { try store.open(resources: resources) }
    #expect(try Data(contentsOf: index) == invalid)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["Library.json"])
}

@Test func naturalSort() {
    let urls = ["10.png", "2.png", "1.png", "11.png"].map { URL(fileURLWithPath: $0) }
    #expect(urls.sorted(by: NaturalSort.precedes).map(\.lastPathComponent) == ["1.png", "2.png", "10.png", "11.png"])
}

@Test func folderImportsInReadingOrder() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let source = folder.appending(path: "曲谱")
    try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
    for name in ["10.png", "2.png", "1.png", ".hidden.png"] {
        try FileManager.default.copyItem(at: sample.appending(path: "01.png"), to: source.appending(path: name))
    }
    try Data().write(to: source.appending(path: "notes.txt"))
    let store = ScoreLibraryStore(root: folder.appending(path: "Library"))
    let score = try store.importing([source])
    #expect(score.pages.map { store.url($0, in: score).lastPathComponent } == ["1-1.png", "2-2.png", "3-10.png"])
}

@Test func imageFormats() async throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let canvas = try Bitmap.context(width: 240, height: 360)
    canvas.setFillColor(gray: 0, alpha: 1)
    canvas.fill(CGRect(x: 20, y: 10, width: 200, height: 340))
    let bitmap = try #require(canvas.makeImage())
    let store = ScoreLibraryStore(root: folder.appending(path: "Library"))
    let renderer = PageRenderer()
    let inputs: [(String, UTType)] = [("jpg", .jpeg), ("jpeg", .jpeg), ("png", .png),
                                        ("heic", .heic), ("tiff", .tiff)]
    for (suffix, type) in inputs {
        let file = folder.appending(path: "page." + suffix)
        let output = try #require(CGImageDestinationCreateWithURL(file as CFURL, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, bitmap, nil)
        try #require(CGImageDestinationFinalize(output))
        let score = try store.importing([file])
        let page = try #require(score.pages.first)
        let preview = try await renderer.render(page: page, url: store.url(page, in: score),
                                                points: CGSize(width: 90, height: 150),
                                                scale: 2, crop: false, paper: .white)
        #expect(preview.width == 180 && preview.height == 270)
    }
    // Single pixel WebP fixture. ImageIO can decode WebP but does not supply a WebP encoder.
    let webp = folder.appending(path: "pixel.webp")
    let data = try #require(Data(base64Encoded: "UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA"))
    try data.write(to: webp)
    let score = try store.importing([webp])
    let page = try #require(score.pages.first)
    let preview = try await renderer.render(page: page, url: store.url(page, in: score),
                                            points: CGSize(width: 90, height: 150),
                                            scale: 2, crop: false, paper: .white)
    #expect(preview.width == 180 && preview.height == 180)
}

@Test func whitespaceIncludesTinyInk() throws {
    let ctx = try Bitmap.context(width: 500, height: 700)
    ctx.setFillColor(red: 0.99, green: 0.99, blue: 0.99, alpha: 1)
    ctx.fill(CGRect(x: 0, y: 0, width: 500, height: 700))
    let empty = try #require(ctx.makeImage())
    let full = try WhitespaceCropper.bounds(of: empty)
    #expect(full.width == 500 && full.height == 700)
    ctx.setFillColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1)
    ctx.fill(CGRect(x: 100, y: 140, width: 300, height: 420))
    let base = try #require(ctx.makeImage())
    let crop = try WhitespaceCropper.bounds(of: base)
    #expect(crop.minX == 90 && crop.minY == 126 && crop.width == 320 && crop.height == 448)
    ctx.setFillColor(red: 0.92, green: 0.92, blue: 0.92, alpha: 1)
    ctx.fill(CGRect(x: 3, y: 18, width: 1, height: 1))
    ctx.fill(CGRect(x: 480, y: 669, width: 1, height: 1))
    let detailed = try #require(ctx.makeImage())
    let safe = try WhitespaceCropper.bounds(of: detailed)
    #expect(safe.minX == 0 && safe.maxX == 491)
    #expect(safe.minY == 16 && safe.maxY == 696)
}

@Test func roundTripAndEdit() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let store = ScoreLibraryStore(root: folder.appending(path: "Library"))
    #expect(!store.hasIndex)
    var score = try store.importing([sample])
    #expect(score.title == "Demo-Sunset-Arpeggio-G")
    #expect(score.pages.count == 3)
    for (index, page) in score.pages.enumerated() {
        let src = sample.appending(path: "0\(index + 1).png")
        let dest = store.url(page, in: score)
        #expect(src != dest)
        #expect(try Data(contentsOf: src) == Data(contentsOf: dest))
    }
    let first = score.pages[0].id
    score.move(first, to: score.pages[2].id)
    #expect(score.pages.last?.id == first)
    score.pages[0].turns = 1
    score.title = "练习"
    let appended = try store.importing([sample.appending(path: "01.png")], into: score)
    #expect(appended.id == score.id && appended.pages.count == 4)
    #expect(appended.pages[2].file != appended.pages[3].file)
    var second = try store.importing([sample.appending(path: "03.png")])
    second.lastOpened = appended.lastOpened.addingTimeInterval(5)
    try store.write([appended, second])
    let read = try ScoreLibraryStore(root: store.root).read()
    #expect(read == [second, appended])
    try store.write([])
    #expect(store.hasIndex)
    #expect(try store.read().isEmpty)
}

@Test func importRejectsBrokenFiles() throws {
    let root = try scratch()
    defer { try? FileManager.default.removeItem(at: root) }
    let store = ScoreLibraryStore(root: root.appending(path: "lib"))
    let file = root.appending(path: "10.png")
    try Data("invalid".utf8).write(to: file)
    #expect(throws: ScoreError.self) { try store.importing([]) }
    #expect(throws: ScoreError.self) { try store.importing([file, sample.appending(path: "02.png")]) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.root.path).isEmpty)
}

@Test func renderSamplesAndThemes() async throws {
    let renderer = PageRenderer()
    let size = CGSize(width: 960, height: 1080)
    for number in 1...3 {
        let url = sample.appending(path: "0\(number).png")
        let page = ScorePage(file: url.lastPathComponent)
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let raw = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let bounds = try WhitespaceCropper.bounds(of: raw)
        #expect(raw.width == 2000 && raw.height == 2828)
        #expect(bounds.width > 900 && bounds.height > 1100)
        let result = try await renderer.render(page: page, url: url, points: size, scale: 2, crop: true, paper: .white)
        #expect(result.width == 1920 || result.height == 2160)
    }
    let url = sample.appending(path: "01.png")
    var page = ScorePage(file: url.lastPathComponent)
    page.turns = 1
    for paper in Paper.allCases {
        let preview = try await renderer.render(page: page, url: url, points: CGSize(width: 300, height: 300),
                                                scale: 2, crop: false, paper: paper)
        #expect(preview.width == 600 && preview.height < 430)
        let pixel = try #require(preview.cropping(to: CGRect(x: 0, y: 0, width: 1, height: 1)))
        let ctx = try Bitmap.context(width: 1, height: 1)
        ctx.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        let bytes = try #require(ctx.data?.assumingMemoryBound(to: UInt8.self))
        let rgb = paper.rgb
        for (i, value) in [rgb.0, rgb.1, rgb.2].enumerated() {
            #expect(abs(Int(bytes[i]) - Int((value * 255).rounded())) <= 2)
        }
    }
}

@Test func multiPagePDFRetina() async throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = folder.appending(path: "sheet.pdf")
    var box = CGRect(x: 0, y: 0, width: 300, height: 400)
    let pdf = try #require(CGContext(file as CFURL, mediaBox: &box, nil))
    for _ in 1...2 {
        pdf.beginPDFPage(nil)
        pdf.setFillColor(gray: 0, alpha: 1)
        pdf.fill(CGRect(x: 50, y: 100, width: 200, height: 260))
        pdf.endPDFPage()
    }
    pdf.closePDF()
    let store = ScoreLibraryStore(root: folder.appending(path: "test"))
    let score = try store.importing([file])
    #expect(score.pages.map(\.pdfIndex) == [0, 1])
    #expect(score.pages[0].file == score.pages[1].file)
    let page = score.pages[1]
    let renderer = PageRenderer()
    let target = CGSize(width: 540, height: 960)
    let raw = try await renderer.render(page: page, url: store.url(page, in: score), points: target,
                                        scale: 2, crop: false, paper: .white)
    #expect(raw.width == 1080 && raw.height == 1440)
    let cropped = try await renderer.render(page: page, url: store.url(page, in: score), points: target,
                                            scale: 2, crop: true, paper: .white)
    #expect(cropped.width == 1080 && abs(cropped.height - 1406) <= 2)
    let ink = try WhitespaceCropper.bounds(of: cropped)
    #expect(ink.height > 1360)
}
