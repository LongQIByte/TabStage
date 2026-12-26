import AppKit
import SwiftUI
import TabStageCore

private final class StageWindow: NSWindow {
    weak var stage: StageWindowController?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, stage?.key(event) == true { return }
        if event.type == .mouseMoved, event.locationInWindow.y < 118 || stage?.hud == true { stage?.reveal() }
        super.sendEvent(event)
    }
}

@MainActor
final class StageWindowController: ObservableObject {
    private let model: AppModel
    private weak var library: NSWindow?
    private var windows: [String: StageWindow] = [:]
    private var activity: NSObjectProtocol?
    private var hideTask: Task<Void, Never>?
    @Published private(set) var hud = false
    var active: Bool { activity != nil }

    init(model: AppModel, library: NSWindow) {
        self.model = model
        self.library = library
    }

    func start() {
        guard !active, model.canEnter else { return }
        library?.orderOut(nil)
        activity = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated],
                                                         reason: "TabStage 全屏练琴")
        NSApp.presentationOptions = [.autoHideMenuBar, .autoHideDock]
        NSApp.activate()
        syncWindows()
        reveal()
    }

    func syncWindows() {
        guard active else { return }
        let all = NSScreen.screens
        let slots = model.layout.slots.filter { slot in all.contains { $0.display.id == slot.id } }
        guard !slots.isEmpty else { stop(); return }
        let keep = Set(slots.map(\.id))
        for id in windows.keys.filter({ !keep.contains($0) }) {
            windows.removeValue(forKey: id)?.close()
        }
        for slot in slots {
            guard let screen = all.first(where: { $0.display.id == slot.id }) else { continue }
            if let window = windows[slot.id] {
                window.setFrame(screen.frame, display: true)
                continue
            }
            let window = StageWindow(contentRect: screen.frame, styleMask: .borderless,
                                     backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.stage = self
            window.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.hasShadow = false
            window.isOpaque = true
            window.acceptsMouseMovedEvents = true
            window.animationBehavior = .none
            window.isRestorable = false
            let view = NSHostingView(rootView: StageView(model: model, stage: self, id: slot.id))
            view.sizingOptions = []
            window.contentView = view
            window.setFrame(screen.frame, display: true)
            windows[slot.id] = window
            window.orderFront(nil)
        }
        if let first = slots.first { windows[first.id]?.makeKeyAndOrderFront(nil) }
    }

    func stop(restore: Bool = true) {
        guard active else { return }
        hideTask?.cancel()
        hud = false
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        NSApp.presentationOptions = []
        for window in windows.values { window.close() }
        windows.removeAll()
        if restore { library?.makeKeyAndOrderFront(nil) }
    }

    fileprivate func reveal() {
        if !hud { hud = true }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            self?.hud = false
        }
    }

    fileprivate func key(_ event: NSEvent) -> Bool {
        let char = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if event.modifierFlags.contains(.command) {
            switch char {
            case "w": stop()
            case "o": model.choose()
            default: return false
            }
            return true
        }
        guard event.modifierFlags.intersection([.control, .option]).isEmpty else { return false }
        switch event.keyCode {
        case 53: stop()
        case 124, 125, 49, 121: model.turn(1)
        case 123, 126, 116: model.turn(-1)
        default:
            switch char {
            case "q": stop()
            case "s": model.swap()
            case "b": model.toggleBuiltIn()
            case "c": model.crop.toggle()
            case "1": model.paper = .white
            case "2": model.paper = .warm
            case "3": model.paper = .night
            case "h":
                if hud { hideTask?.cancel(); hud = false } else { reveal() }
            default: return false
            }
        }
        return true
    }
}
