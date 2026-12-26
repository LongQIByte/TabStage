import AppKit
import TabStageCore

extension NSScreen {
    var display: Display {
        let number = (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber).uint32Value
        let uuid = CGDisplayCreateUUIDFromDisplayID(number).takeRetainedValue()
        return Display(id: CFUUIDCreateString(nil, uuid) as String, name: localizedName,
                       builtIn: CGDisplayIsBuiltin(number) != 0, frame: frame, scale: backingScaleFactor)
    }
}

@MainActor
func diagnose(_ count: Int) {
    let screens = NSScreen.screens.map(\.display)
    let layout = DisplayLayoutEngine(screens)
    print("TabStage • \(screens.count) 块屏幕 • \(count) 页 • 每组 \(layout.capacity) 页 • \(layout.spreadCount(count)) 组")
    for screen in screens {
        let kind = screen.builtIn ? "内置" : "外接"
        let status = layout.slots.first { $0.id == screen.id }.map { "\($0.capacity) 页" } ?? "已排除"
        print("\(screen.name) | \(kind) | \(screen.frame) | \(screen.scale)× | \(screen.orientation) | \(status)")
    }
    for index in 0..<layout.spreadCount(count) {
        let pages = layout.pages(count, spread: index)
        print("第 \(index + 1) 组  " + layout.slots.map { slot in
            let numbers = pages[slot.id, default: []].map { "P\($0)" }
            return slot.display.name + " " + (numbers.isEmpty ? "—" : numbers.joined(separator: " + "))
        }.joined(separator: "  →  "))
    }
}
