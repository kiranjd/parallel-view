import Foundation

public struct WindowRect: Codable, Equatable, Hashable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var right: Int { x + width }
    public var bottom: Int { y + height }

    public func overlapArea(with other: WindowRect) -> Int {
        let overlapWidth = max(0, min(right, other.right) - max(x, other.x))
        let overlapHeight = max(0, min(bottom, other.bottom) - max(y, other.y))
        return overlapWidth * overlapHeight
    }

    public var center: (x: Double, y: Double) {
        (Double(x) + Double(width) / 2.0, Double(y) + Double(height) / 2.0)
    }

    public func isClose(to other: WindowRect, tolerance: Int = 2) -> Bool {
        abs(x - other.x) <= tolerance
            && abs(y - other.y) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

public struct DisplayInfo: Codable, Equatable, Hashable {
    public var id: UInt32
    public var index: Int
    public var rect: WindowRect
    public var isBuiltin: Bool

    public init(id: UInt32, index: Int, rect: WindowRect, isBuiltin: Bool) {
        self.id = id
        self.index = index
        self.rect = rect
        self.isBuiltin = isBuiltin
    }
}

public struct ManagedWindow: Codable, Equatable, Hashable {
    public var index: Int
    public var rect: WindowRect
    public var focused: Bool

    public init(index: Int, rect: WindowRect, focused: Bool) {
        self.index = index
        self.rect = rect
        self.focused = focused
    }
}

public enum LayoutMode: String, Codable, CaseIterable {
    case auto
    case halves
    case thirds
    case twoThirdLeft = "two-third-left"
    case twoThirdRight = "two-third-right"
    case six

    public var menuTitle: String {
        switch self {
        case .auto: "Auto"
        case .halves: "Halves"
        case .thirds: "Thirds"
        case .twoThirdLeft: "Two Third Left"
        case .twoThirdRight: "Two Third Right"
        case .six: "Six"
        }
    }
}

public enum DisplayTarget: String, Codable, CaseIterable {
    case builtin
    case external
    case both

    public var title: String {
        switch self {
        case .builtin: "Mac Screen"
        case .external: "External Display"
        case .both: "Both Displays"
        }
    }
}

public struct PlannedSlot: Codable, Equatable, Hashable {
    public var display: DisplayInfo
    public var rect: WindowRect

    public init(display: DisplayInfo, rect: WindowRect) {
        self.display = display
        self.rect = rect
    }
}
