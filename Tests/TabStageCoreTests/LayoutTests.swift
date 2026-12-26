import Foundation
import Testing
@testable import TabStageCore

private func screen(_ name: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int, builtIn: Bool = false) -> Display {
    Display(id: name, name: name, builtIn: builtIn, frame: CGRect(x: x, y: y, width: w, height: h), scale: 2)
}
private let mac = screen("Built-in", 0, 0, 1440, 900, builtIn: true)
private let left = screen("Landscape", -480, 900, 1920, 1080)
private let right = screen("Portrait", 1440, 600, 1080, 1920)
private let screens = [mac, right, left]

@Test(arguments: 1...7) func mixedOrientationLayout(count: Int) {
    let plan = DisplayLayoutEngine(screens)
    #expect(plan.slots.map(\.id) == [left.id, right.id])
    #expect(plan.capacity == 3)
    #expect(plan.spreadCount(count) == (count + 2) / 3)
    for index in 0..<plan.spreadCount(count) {
        let pages = plan.pages(count, spread: index)
        #expect(pages[mac.id] == nil)
        #expect(pages[left.id] == [index * 3 + 1, index * 3 + 2].filter { $0 <= count })
        #expect(pages[right.id] == [index * 3 + 3].filter { $0 <= count })
    }
    #expect(plan.pages(count, spread: -1).isEmpty)
    #expect(plan.pages(count, spread: plan.spreadCount(count)).isEmpty)
}

@Test func orderAndInclusion() {
    var prefs = LayoutPreferences()
    prefs.order = [right.id, left.id]
    let swapped = DisplayLayoutEngine(screens, preferences: prefs).pages(3, spread: 0)
    #expect(swapped == [right.id: [1], left.id: [2, 3]])
    prefs.order = []
    prefs.includeBuiltIn = true
    let plan = DisplayLayoutEngine(screens, preferences: prefs)
    #expect(plan.pages(5, spread: 0) == [left.id: [1, 2], mac.id: [3, 4], right.id: [5]])
    #expect(plan.spreadCount(6) == 2)
}

@Test func capacities() {
    #expect(DisplayLayoutEngine([mac]).capacity == 2)
    #expect(DisplayLayoutEngine([mac, right]).capacity == 1)
    let wide = screen("wide", 0, 1000, 2200, 1000)
    #expect(DisplayLayoutEngine([wide]).capacity == 3)
    #expect(DisplayLayoutEngine([wide, mac], preferences: { var p = LayoutPreferences(); p.includeBuiltIn = true; return p }()).slots.first?.id == wide.id)
    var prefs = LayoutPreferences()
    prefs.overrides = [left.id: .one, right.id: .three]
    #expect(DisplayLayoutEngine(screens, preferences: prefs).pages(4, spread: 0)[right.id] == [2, 3, 4])
    prefs.overrides = [left.id: .off, right.id: .off]
    #expect(DisplayLayoutEngine(screens, preferences: prefs).spreadCount(3) == 0)
    #expect(DisplayLayoutEngine([]).pages(3, spread: 0).isEmpty)
}

@Test func fingerprint() throws {
    let domain = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    var prefs = LayoutPreferences()
    prefs.includeBuiltIn = true
    prefs.overrides[left.id] = .one
    prefs.order = [right.id, left.id, mac.id]
    prefs.save(for: screens, in: defaults)
    #expect(LayoutPreferences.load(for: screens.reversed(), from: defaults) == prefs)
    #expect(LayoutPreferences.load(for: [mac, left], from: defaults) == LayoutPreferences())
    #expect(LayoutPreferences.load(for: [mac, left, screen(right.id, 1440, 600, 1920, 1080)], from: defaults) == LayoutPreferences())
}
