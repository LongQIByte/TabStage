import AppKit
import SwiftUI
import TabStageCore

typealias ViewState<Value> = SwiftUI.State<Value>

@main
@MainActor
enum RenderPreviews {
    static func main() throws {
        let args = CommandLine.arguments
        let resources = URL(fileURLWithPath: args[1], isDirectory: true)
        let scratch = URL(fileURLWithPath: args[2], isDirectory: true)
        let output = URL(fileURLWithPath: args[3], isDirectory: true)
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        app.applicationIconImage = NSImage(contentsOf: resources.appending(path: "AppIcon.icns"))

        let displays = [
            Display(id: "landscape", name: "Landscape", builtIn: false,
                    frame: CGRect(x: 0, y: 900, width: 1600, height: 1050), scale: 2),
            Display(id: "portrait", name: "Portrait", builtIn: false,
                    frame: CGRect(x: 1600, y: 350, width: 1050, height: 1600), scale: 2),
            Display(id: "laptop", name: "Built-in", builtIn: true,
                    frame: CGRect(x: 80, y: 0, width: 1440, height: 900), scale: 2)
        ]
        let model = AppModel(store: ScoreLibraryStore(root: scratch.appending(path: "Library")))
        model.bootstrap(resources: resources, displays: displays)
        precondition(model.current?.title == "Sunset Arpeggio" && model.pageCount == 3)
        precondition(model.pages == ["landscape": [1, 2], "portrait": [3]])

        func capture<V: View>(_ view: V, size: NSSize, name: String) throws {
            let rect = CGRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: .aqua)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            let host = NSHostingView(rootView: view)
            host.sizingOptions = []
            window.contentView = host
            host.frame = rect
            window.displayIfNeeded()
            host.layoutSubtreeIfNeeded()
            // Allow SwiftUI's asynchronous page and thumbnail tasks to paint.
            RunLoop.main.run(until: Date().addingTimeInterval(1.5))
            host.layoutSubtreeIfNeeded()
            precondition(!window.isVisible)
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: rect) else { throw ScoreError.render }
            host.cacheDisplay(in: rect, to: bitmap)
            // Export in standard sRGB without embedding the local display profile.
            guard let rgb = bitmap.converting(to: .sRGB, renderingIntent: .default),
                  let png = rgb.representation(using: .png, properties: [:]) else { throw ScoreError.render }
            try png.write(to: output.appending(path: name + ".png"), options: .atomic)
            print("\(name)  \(bitmap.pixelsWide) × \(bitmap.pixelsHigh)  offscreen")
        }

        try capture(LibraryView(model: model), size: NSSize(width: 1120, height: 790), name: "library")
        let stage = StageWindowController(model: model, library: NSWindow())
        for slot in model.layout.slots {
            try capture(StageView(model: model, stage: stage, id: slot.id),
                        size: slot.display.frame.size, name: slot.id)
        }
        precondition(!stage.active)
    }
}
