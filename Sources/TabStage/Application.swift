import AppKit
import SwiftUI
import TabStageCore

@main
enum TabStageApplication {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--diagnose-displays") {
            var count = 3
            if let index = args.firstIndex(of: "--pages") {
                guard index + 1 < args.count, let n = Int(args[index + 1]), n > 0, n < Int.max else {
                    FileHandle.standardError.write(Data("请用 --pages 指定正整数页数。\n".utf8))
                    exit(2)
                }
                count = n
            }
            _ = NSApplication.shared
            diagnose(count)
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.regular)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var window: NSWindow?
    private var stage: StageWindowController?
    private var pending: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenu()
        model.bootstrap()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1120, height: 790),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.title = "TabStage · 吉他谱多屏展台"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.contentMinSize = NSSize(width: 960, height: 690)
        let host = NSHostingView(rootView: LibraryView(model: model))
        host.sizingOptions = []
        window.contentView = host
        window.center()
        window.setFrameAutosaveName("TabStageLibrary")
        self.window = window
        stage = StageWindowController(model: model, library: window)
        model.stage = stage
        window.makeKeyAndOrderFront(nil)
        if !pending.isEmpty {
            model.load(pending)
            pending.removeAll()
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if window != nil { model.refreshDisplays() }
    }

    func application(_ sender: NSApplication, open urls: [URL]) {
        if window == nil {
            pending += urls
        } else {
            if stage?.active != true { window?.makeKeyAndOrderFront(nil) }
            model.load(urls)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if stage?.active != true { window?.makeKeyAndOrderFront(nil) }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        stage?.stop(restore: false)
        NSApp.presentationOptions = []
    }

    @objc private func openScore() { model.choose() }
    @objc private func closeWindow() {
        if stage?.active == true { stage?.stop() } else { window?.performClose(nil) }
    }

    @objc private func pasteScore() {
        let board = NSPasteboard.general
        let files = board.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
        if !files, !board.canReadObject(forClasses: [NSImage.self], options: nil),
           let text = NSApp.keyWindow?.firstResponder as? NSTextView, text.isEditable {
            text.paste(nil)
        } else { model.paste() }
    }

    private func installMenu() {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let item = main.addItem(withTitle: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title)
            item.submenu = menu
            return menu
        }
        let app = submenu("TabStage")
        app.addItem(withTitle: "关于 TabStage", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "隐藏 TabStage", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(withTitle: "退出 TabStage", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let file = submenu("文件")
        file.addItem(withTitle: "导入曲谱…", action: #selector(openScore), keyEquivalent: "o").target = self
        file.addItem(withTitle: "关闭窗口", action: #selector(closeWindow), keyEquivalent: "w").target = self
        let edit = submenu("编辑")
        edit.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "粘贴", action: #selector(pasteScore), keyEquivalent: "v").target = self
        edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = main
    }
}

// Select SwiftUI’s property wrapper explicitly. The CLT SDK also exports a State macro without its plug-in.
typealias ViewState<Value> = SwiftUI.State<Value>
