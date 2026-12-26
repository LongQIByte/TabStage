import Foundation
import CoreGraphics

public struct Display: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let builtIn: Bool
    public let frame: CGRect
    public let scale: CGFloat

    public init(id: String, name: String, builtIn: Bool, frame: CGRect, scale: CGFloat) {
        self.id = id
        self.name = name
        self.builtIn = builtIn
        self.frame = frame
        self.scale = scale
    }

    public var defaultCapacity: Int {
        if frame.height > frame.width { return 1 }
        return frame.width >= 2.2 * frame.height ? 3 : 2
    }

    public var orientation: String { ["竖屏", "横屏", "超宽屏"][defaultCapacity - 1] }
}

public enum Capacity: Int, Codable, CaseIterable, Sendable {
    case auto = -1, off, one, two, three

    public var title: String {
        switch self {
        case .auto: "自动"
        case .off: "停用"
        default: "\(rawValue) 页"
        }
    }
}

public struct LayoutPreferences: Codable, Sendable, Equatable {
    public var includeBuiltIn = false
    public var overrides: [String: Capacity] = [:]
    public var order: [String] = []

    public init() {}

    private static func key(_ displays: [Display]) -> String {
        "Layout." + displays.map { "\($0.id)|\($0.name)|\($0.orientation)" }.sorted().joined(separator: ";")
    }

    public static func load(for displays: [Display], from defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: key(displays)),
              let value = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return value
    }

    public func save(for displays: [Display], in defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key(displays))
    }
}

public struct DisplayLayoutEngine: Sendable {
    public struct Slot: Identifiable, Sendable {
        public let display: Display
        public let capacity: Int
        public var id: String { display.id }
    }

    public let slots: [Slot]
    public let capacity: Int

    public init(_ displays: [Display], preferences: LayoutPreferences = .init()) {
        let external = displays.contains { !$0.builtIn }
        let ranked = displays.sorted {
            let a = preferences.order.firstIndex(of: $0.id) ?? Int.max
            let b = preferences.order.firstIndex(of: $1.id) ?? Int.max
            if a != b { return a < b }
            if $0.frame.minX != $1.frame.minX { return $0.frame.minX < $1.frame.minX }
            if $0.frame.maxY != $1.frame.maxY { return $0.frame.maxY > $1.frame.maxY }
            return $0.id < $1.id
        }
        slots = ranked.compactMap { screen in
            if screen.builtIn && external && !preferences.includeBuiltIn { return nil }
            let mode = preferences.overrides[screen.id] ?? .auto
            if mode == .off { return nil }
            return Slot(display: screen, capacity: mode == .auto ? screen.defaultCapacity : mode.rawValue)
        }
        capacity = slots.reduce(0) { $0 + $1.capacity }
    }

    public func spreadCount(_ count: Int) -> Int {
        guard capacity > 0, count > 0 else { return 0 }
        return 1 + (count - 1) / capacity
    }

    /// One-based page numbers. Spread indices start at zero.
    public func pages(_ count: Int, spread: Int) -> [String: [Int]] {
        guard spread >= 0, spread < spreadCount(count) else { return [:] }
        var next = spread * capacity + 1
        var result: [String: [Int]] = [:]
        for slot in slots {
            let end = min(next + slot.capacity, count + 1)
            result[slot.id] = Array(next..<end)
            next = end
        }
        return result
    }

    public func description(_ count: Int, spread: Int) -> String {
        guard capacity > 0 else { return "请启用至少一块屏幕" }
        guard count > 0 else { return "还未选择曲谱" }
        let start = spread * capacity + 1, end = min(count, start + capacity - 1)
        let range = start == end ? "\(start)" : "\(start)–\(end)"
        let groups = spreadCount(count)
        let status = groups == 1 ? "全谱已平铺" : "第 \(spread + 1) / \(groups) 组"
        return "第 \(range) 页 / 共 \(count) 页 · \(status)"
    }
}
