import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

public enum NaturalSort {
    public static func precedes(_ a: URL, _ b: URL) -> Bool {
        let comparison = a.lastPathComponent.localizedStandardCompare(b.lastPathComponent)
        return comparison == .orderedSame ? a.path < b.path : comparison == .orderedAscending
    }
}

public struct ScorePage: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let file: String
    public let pdfIndex: Int?
    public var turns: Int = 0

    public init(file: String, pdfIndex: Int? = nil) {
        self.id = UUID()
        self.file = file
        self.pdfIndex = pdfIndex
    }
}

public struct Score: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var pages: [ScorePage]
    public var lastOpened: Date

    public mutating func move(_ source: UUID, to destination: UUID) {
        guard let a = pages.firstIndex(where: { $0.id == source }),
              let b = pages.firstIndex(where: { $0.id == destination }), a != b else { return }
        let page = pages.remove(at: a)
        pages.insert(page, at: b)
    }
}

public enum ScoreError: LocalizedError {
    case empty, unreadable(String), locked(String), render, damagedLibrary
    public var errorDescription: String? {
        switch self {
        case .empty: "没有找到可用的图片或 PDF。请检查文件或文件夹。"
        case .unreadable(let name): "无法读取「\(name)」，请检查文件格式与权限。"
        case .locked(let name): "「\(name)」已加密，请先解锁并另存为 PDF。"
        case .render: "此页无法显示，请检查原文件或重新导入。"
        case .damagedLibrary: "曲谱库索引异常，已停止写入以保护原文件。"
        }
    }
}

public struct ScoreLibraryStore: Sendable {
    public let root: URL
    private var index: URL { root.appending(path: "Library.json") }
    public var hasIndex: Bool { FileManager.default.fileExists(atPath: index.path) }

    public init(root: URL = URL.applicationSupportDirectory.appending(path: "TabStage")) {
        self.root = root
    }

    public func directory(_ score: Score) -> URL { root.appending(path: score.id.uuidString) }
    public func url(_ page: ScorePage, in score: Score) -> URL { directory(score).appending(path: page.file) }

    /// An existing index, even an empty one, belongs to the user.
    public func open(resources: URL?) throws -> [Score] {
        guard !hasIndex else { return try read() }
        guard let demo = resources?.appending(path: "Samples/Demo-Sunset-Arpeggio-G"),
              FileManager.default.fileExists(atPath: demo.path) else { return [] }
        let score = try importing([demo], title: "Sunset Arpeggio")
        try write([score])
        return [score]
    }

    public func read() throws -> [Score] {
        guard hasIndex else { return [] }
        let scores = try JSONDecoder().decode([Score].self, from: Data(contentsOf: index))
        guard Set(scores.map(\.id)).count == scores.count,
              scores.allSatisfy({ !$0.pages.isEmpty && $0.pages.allSatisfy {
                  !$0.file.hasPrefix("/") && !$0.file.split(separator: "/").contains("..")
              } }) else { throw ScoreError.damagedLibrary }
        return scores.sorted { $0.lastOpened > $1.lastOpened }
    }

    public func write(_ scores: [Score]) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder().encode(scores).write(to: index, options: .atomic)
    }

    public func removeFiles(of score: Score) throws {
        if FileManager.default.fileExists(atPath: directory(score).path) {
            try FileManager.default.trashItem(at: directory(score), resultingItemURL: nil)
        }
    }

    private func expand(_ inputs: [URL]) throws -> [URL] {
        var files: [URL] = []
        for url in inputs.sorted(by: NaturalSort.precedes) {
            let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .contentTypeKey])
            if values.isSymbolicLink == true { continue }
            if values.isDirectory == true {
                let contents = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                                                            options: [.skipsHiddenFiles])
                files += try expand(contents.filter { (try? $0.resourceValues(forKeys: [.isPackageKey]).isPackage) != true })
            } else if values.isRegularFile == true,
                      let type = values.contentType ?? UTType(filenameExtension: url.pathExtension),
                      type.conforms(to: .pdf) || type.conforms(to: .image) {
                files.append(url)
            }
        }
        return files
    }

    /// Each batch owns a separate directory, so appending another "01.png" never replaces a page.
    public func importing(_ inputs: [URL], into original: Score? = nil, title: String? = nil) throws -> Score {
        let files = try expand(inputs)
        guard let first = files.first else { throw ScoreError.empty }
        let name = inputs.count == 1 ? inputs[0].deletingPathExtension().lastPathComponent :
            first.deletingLastPathComponent().lastPathComponent
        var score = original ?? Score(id: UUID(), title: title ?? (name.isEmpty ? "新曲谱" : name),
                                      pages: [], lastOpened: Date())
        let batch = UUID().uuidString
        let target = directory(score).appending(path: batch)
        let fm = FileManager.default
        try fm.createDirectory(at: target, withIntermediateDirectories: true)
        do {
            for (i, file) in files.enumerated() {
                try Task.checkCancellation()
                let filename = "\(i + 1)-\(file.lastPathComponent)"
                let copy = target.appending(path: filename)
                try fm.copyItem(at: file, to: copy)
                let relative = batch + "/" + filename
                if file.pathExtension.lowercased() == "pdf" || (try? file.resourceValues(forKeys: [.contentTypeKey]).contentType) == .pdf {
                    guard let pdf = PDFDocument(url: copy) else { throw ScoreError.unreadable(file.lastPathComponent) }
                    guard !pdf.isLocked else { throw ScoreError.locked(file.lastPathComponent) }
                    guard pdf.pageCount > 0 else { throw ScoreError.unreadable(file.lastPathComponent) }
                    score.pages += (0..<pdf.pageCount).map { ScorePage(file: relative, pdfIndex: $0) }
                } else {
                    guard let image = CGImageSourceCreateWithURL(copy as CFURL, nil),
                          CGImageSourceGetCount(image) > 0,
                          CGImageSourceCreateImageAtIndex(image, 0, nil) != nil else {
                        throw ScoreError.unreadable(file.lastPathComponent)
                    }
                    score.pages.append(ScorePage(file: relative))
                }
            }
            score.lastOpened = Date()
            return score
        } catch {
            try? fm.removeItem(at: original == nil ? directory(score) : target)
            throw error
        }
    }
}
