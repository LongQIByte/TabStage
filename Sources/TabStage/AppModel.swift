import AppKit
import SwiftUI
import TabStageCore

@MainActor
final class AppModel: ObservableObject {
    let store: ScoreLibraryStore
    weak var stage: StageWindowController?
    @Published private(set) var scores: [Score] = []
    @Published private(set) var selection: UUID?
    @Published private(set) var displays: [Display] = []
    @Published private(set) var preferences = LayoutPreferences()
    @Published private(set) var spread = 0
    @Published private(set) var busy = false
    @Published private(set) var pasteSession: UUID?
    @Published var query = ""
    @Published var crop = true
    @Published var paper = Paper.white
    @Published var autoOpen = UserDefaults.standard.object(forKey: "AutoOpen") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoOpen, forKey: "AutoOpen") }
    }
    @Published var error: String?
    private var writable = true
    var current: Score? { scores.first { $0.id == selection } }
    var layout: DisplayLayoutEngine { DisplayLayoutEngine(displays, preferences: preferences) }
    var pageCount: Int { current?.pages.count ?? 0 }
    var groups: Int { layout.spreadCount(pageCount) }
    var pages: [String: [Int]] { layout.pages(pageCount, spread: spread) }
    var status: String { layout.description(pageCount, spread: spread) }
    var canInclude: Bool { displays.contains { $0.builtIn } && layout.slots.contains { !$0.display.builtIn } }
    var includesMac: Bool { layout.slots.contains { $0.display.builtIn } }
    var canEnter: Bool { !busy && groups > 0 }

    init(store: ScoreLibraryStore = ScoreLibraryStore()) {
        self.store = store
    }

    func bootstrap(resources: URL? = Bundle.main.resourceURL, displays: [Display] = NSScreen.screens.map(\.display)) {
        refreshDisplays(displays)
        do {
            scores = try store.open(resources: resources)
            selection = scores.first?.id
        } catch {
            writable = !store.hasIndex
            self.error = "无法打开曲谱库。\(error.localizedDescription)"
        }
    }

    func refreshDisplays(_ next: [Display] = NSScreen.screens.map(\.display)) {
        let first = spread * layout.capacity
        displays = next
        preferences = .load(for: displays)
        relayout(first)
        stage?.syncWindows()
    }

    private func relayout(_ anchor: Int) {
        spread = min(anchor / max(1, layout.capacity), max(0, groups - 1))
        if layout.capacity == 0 { stage?.stop() }
    }

    private func updateLayout(_ edit: (inout LayoutPreferences) -> Void) {
        let first = spread * layout.capacity
        var changed = preferences
        edit(&changed)
        guard DisplayLayoutEngine(displays, preferences: changed).capacity > 0 else {
            NSSound.beep()
            return
        }
        preferences = changed
        changed.save(for: displays)
        relayout(first)
        stage?.syncWindows()
    }

    func setCapacity(_ value: Capacity, for screen: Display) {
        updateLayout { prefs in
            prefs.overrides[screen.id] = value == .auto ? nil : value
            if screen.builtIn { prefs.includeBuiltIn = value != .off }
        }
    }

    func toggleBuiltIn() {
        guard canInclude, let mac = displays.first(where: \.builtIn) else { return }
        let enable = !includesMac
        updateLayout { prefs in
            prefs.includeBuiltIn = enable
            if prefs.overrides[mac.id] == .off { prefs.overrides.removeValue(forKey: mac.id) }
        }
    }

    func swap() {
        var order = layout.slots.map(\.id)
        guard order.count >= 2 else { return }
        let first = order.removeFirst()
        order.append(first)
        updateLayout { $0.order = order }
    }

    func resetLayout() { updateLayout { $0 = LayoutPreferences() } }

    func turn(_ delta: Int) {
        spread = max(0, min(groups - 1, spread + delta))
    }

    func select(_ id: UUID) {
        if selection != id {
            pasteSession = nil
            selection = id
            spread = 0
        }
    }

    @discardableResult
    private func commit(_ updated: [Score]) -> Bool {
        guard writable else { error = ScoreError.damagedLibrary.localizedDescription; return false }
        do {
            let sorted = updated.sorted { $0.lastOpened > $1.lastOpened }
            try store.write(sorted)
            scores = sorted
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func edit(_ id: UUID, change: (inout Score) -> Void) {
        guard !busy, let i = scores.firstIndex(where: { $0.id == id }) else { return }
        var next = scores
        change(&next[i])
        guard !next[i].pages.isEmpty else { return }
        if commit(next) { spread = min(spread, max(0, groups - 1)) }
    }

    func delete(_ score: Score) {
        guard !busy, commit(scores.filter { $0.id != score.id }) else { return }
        if selection == score.id {
            selection = scores.first?.id
            spread = 0
            pasteSession = nil
        }
        do { try store.removeFiles(of: score) }
        catch { self.error = "索引已移除，未能将副本移至废纸篓。\(error.localizedDescription)" }
    }

    func enter() {
        guard canEnter, let id = selection else { return }
        pasteSession = nil
        edit(id) { $0.lastOpened = Date() }
        stage?.start()
    }

    func finishPasting() { pasteSession = nil }

    func choose(append: Bool = false) {
        guard !busy else { return }
        let wasStaging = stage?.active == true
        if wasStaging { stage?.stop() }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .pdf, .folder]
        panel.prompt = append ? "添加到曲谱" : "导入曲谱"
        if panel.runModal() == .OK {
            load(panel.urls, append: append, forceStage: wasStaging)
        } else if wasStaging { stage?.start() }
    }

    func load(_ urls: [URL], append: Bool = false, paste: Bool = false,
              temporary: URL? = nil, forceStage: Bool = false) {
        guard !urls.isEmpty, writable, !busy else {
            if let temporary { try? FileManager.default.removeItem(at: temporary) }
            if !writable { error = ScoreError.damagedLibrary.localizedDescription }
            else { NSSound.beep() }
            return
        }
        busy = true
        let original = append ? current : nil
        let title = paste ? "粘贴的曲谱 " + Date.now.formatted(date: .omitted, time: .shortened) : nil
        let store = store
        let shouldStart = forceStage || (!append && !paste && autoOpen && stage?.active != true)
        Task {
            defer {
                busy = false
                if let temporary { try? FileManager.default.removeItem(at: temporary) }
            }
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try store.importing(urls, into: original, title: title)
                }.value
                guard commit(scores.filter { $0.id != result.id } + [result]) else {
                    stage?.stop()
                    return
                }
                select(result.id)
                pasteSession = paste ? result.id : nil
                query = ""
                spread = 0
                busy = false
                if shouldStart { enter() }
            } catch {
                stage?.stop()
                self.error = error.localizedDescription
            }
        }
    }

    func paste() {
        guard !busy else { return }
        let board = NSPasteboard.general
        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            load(urls, append: pasteSession != nil, paste: true)
            return
        }
        let images = board.readObjects(forClasses: [NSImage.self]) as? [NSImage] ?? []
        guard !images.isEmpty else { error = "请先复制图片或曲谱文件。"; return }
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, image) in images.enumerated() {
                guard let data = image.tiffRepresentation else { throw ScoreError.render }
                try data.write(to: folder.appending(path: "\(i + 1).tiff"))
            }
            load([folder], append: pasteSession != nil, paste: true, temporary: folder)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            self.error = error.localizedDescription
        }
    }
}
