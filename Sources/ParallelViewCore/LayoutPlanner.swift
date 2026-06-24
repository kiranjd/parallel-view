import Foundation

public enum LayoutError: Error, Equatable, CustomStringConvertible {
    case noDisplays
    case internalWindowLimit(Int)
    case emptyWindowSet

    public var description: String {
        switch self {
        case .noDisplays:
            "No displays found."
        case .internalWindowLimit(let count):
            "Internal display supports at most 4 Codex windows, got \(count)."
        case .emptyWindowSet:
            "No Codex windows found."
        }
    }
}

public struct LayoutPlanner {
    public var topInset: Int
    public var gap: Int

    public init(topInset: Int = 0, gap: Int = 0) {
        self.topInset = topInset
        self.gap = gap
    }

    public func selectedDisplay(displays: [DisplayInfo], windows: [ManagedWindow]) throws -> DisplayInfo {
        guard !displays.isEmpty else { throw LayoutError.noDisplays }

        let externalDisplays = displays.filter { !$0.isBuiltin }
        if let rightmostExternal = externalDisplays.max(by: { ($0.rect.x, $0.rect.width) < ($1.rect.x, $1.rect.width) }) {
            return rightmostExternal
        }

        if !windows.isEmpty {
            return displays.max { lhs, rhs in
                let lhsOverlap = windows.reduce(0) { $0 + $1.rect.overlapArea(with: lhs.rect) }
                let rhsOverlap = windows.reduce(0) { $0 + $1.rect.overlapArea(with: rhs.rect) }
                return lhsOverlap < rhsOverlap
            } ?? displays[0]
        }

        return displays.first(where: \.isBuiltin) ?? displays[0]
    }

    public func targetWindowLimit(for display: DisplayInfo) -> Int {
        display.isBuiltin ? 4 : 6
    }

    public func maxWindowCount(displays: [DisplayInfo], target: DisplayTarget) -> Int {
        switch target {
        case .builtin:
            return builtinDisplay(from: displays) == nil ? 0 : 4
        case .external:
            return externalDisplay(from: displays) == nil ? maxWindowCount(displays: displays, target: .builtin) : 6
        case .both:
            let hasExternal = externalDisplay(from: displays) != nil
            let hasBuiltin = builtinDisplay(from: displays) != nil
            if hasExternal && hasBuiltin { return 8 }
            if hasExternal { return 6 }
            if hasBuiltin { return 4 }
            return 0
        }
    }

    public func plannedSlots(displays: [DisplayInfo], count rawCount: Int, mode: LayoutMode, target: DisplayTarget) throws -> [PlannedSlot] {
        guard !displays.isEmpty else { throw LayoutError.noDisplays }
        let count = max(0, rawCount)

        switch target {
        case .builtin:
            let display = builtinDisplay(from: displays) ?? displays[0]
            return try slots(display: display, count: min(count, 4), mode: mode).map {
                PlannedSlot(display: display, rect: $0)
            }

        case .external:
            let display = externalDisplay(from: displays) ?? builtinDisplay(from: displays) ?? displays[0]
            let limit = display.isBuiltin ? 4 : 6
            return try slots(display: display, count: min(count, limit), mode: mode).map {
                PlannedSlot(display: display, rect: $0)
            }

        case .both:
            guard let external = externalDisplay(from: displays) else {
                return try plannedSlots(displays: displays, count: count, mode: mode, target: .builtin)
            }
            guard let builtin = builtinDisplay(from: displays) else {
                return try plannedSlots(displays: displays, count: count, mode: mode, target: .external)
            }

            let managedCount = min(count, 8)
            let builtinCount = managedCount <= 3 ? 0 : min(2, managedCount - 3)
            let externalCount = managedCount - builtinCount

            let externalSlots = try slots(display: external, count: externalCount, mode: mode).map {
                PlannedSlot(display: external, rect: $0)
            }
            let builtinSlots = try slots(display: builtin, count: builtinCount, mode: .auto).map {
                PlannedSlot(display: builtin, rect: $0)
            }
            return externalSlots + builtinSlots
        }
    }

    public func slots(display: DisplayInfo, count rawCount: Int, mode: LayoutMode) throws -> [WindowRect] {
        let count = max(0, rawCount)
        if display.isBuiltin && count > 4 {
            throw LayoutError.internalWindowLimit(count)
        }

        let usable = WindowRect(
            x: display.rect.x,
            y: display.rect.y + topInset,
            width: display.rect.width,
            height: max(1, display.rect.height - topInset)
        )

        switch mode {
        case .auto:
            return display.isBuiltin
                ? internalAutoSlots(usable: usable, count: count)
                : externalAutoSlots(usable: usable, count: count)
        case .halves:
            return columns(usable, weights: [1, 1]).prefix(count).map { $0 }
        case .thirds:
            return columns(usable, weights: [1, 1, 1]).prefix(count).map { $0 }
        case .twoThirdLeft:
            return columns(usable, weights: [2, 1]).prefix(count).map { $0 }
        case .twoThirdRight:
            return columns(usable, weights: [1, 2]).prefix(count).map { $0 }
        case .six:
            return columns(usable, weights: [1, 1, 1])
                .flatMap { splitVertical($0, parts: 2) }
                .prefix(count)
                .map { $0 }
        }
    }

    private func externalAutoSlots(usable: WindowRect, count: Int) -> [WindowRect] {
        if count <= 0 { return [] }
        if count == 1 { return Array(columns(usable, weights: [1, 1]).prefix(1)) }
        if count == 2 { return columns(usable, weights: [1, 1]) }
        if count == 3 { return columns(usable, weights: [1, 1, 1]) }

        let baseColumns = columns(usable, weights: [1, 1, 1])
        let splitCount = min(3, count - 3)
        var topSlots: [WindowRect] = []
        var lowerSlots: [WindowRect] = []

        for (index, column) in baseColumns.enumerated() {
            if index < splitCount {
                let halves = splitVertical(column, parts: 2)
                topSlots.append(halves[0])
                lowerSlots.append(halves[1])
            } else {
                topSlots.append(column)
            }
        }

        return Array((topSlots + lowerSlots).prefix(count))
    }

    private func internalAutoSlots(usable: WindowRect, count: Int) -> [WindowRect] {
        if count <= 0 { return [] }
        if count == 1 { return [usable] }
        if count == 2 { return columns(usable, weights: [1, 1]) }

        let halves = columns(usable, weights: [1, 1])
        if count == 3 {
            return [halves[0]] + splitVertical(halves[1], parts: 2)
        }
        return splitVertical(halves[0], parts: 2) + splitVertical(halves[1], parts: 2)
    }

    private func columns(_ usable: WindowRect, weights: [Int]) -> [WindowRect] {
        let totalWeight = weights.reduce(0, +)
        let totalGap = gap * max(0, weights.count - 1)
        let availableWidth = max(1, usable.width - totalGap)
        var x = usable.x
        var output: [WindowRect] = []

        for (index, weight) in weights.enumerated() {
            let width: Int
            if index == weights.count - 1 {
                width = usable.right - x
            } else {
                width = max(1, Int((Double(availableWidth) * Double(weight) / Double(totalWeight)).rounded()))
            }

            output.append(WindowRect(x: x, y: usable.y, width: width, height: usable.height))
            x += width + gap
        }

        return output
    }

    private func splitVertical(_ rect: WindowRect, parts: Int) -> [WindowRect] {
        let totalGap = gap * max(0, parts - 1)
        let baseHeight = max(1, (rect.height - totalGap) / parts)
        var y = rect.y
        var output: [WindowRect] = []

        for index in 0..<parts {
            let height = index == parts - 1 ? rect.bottom - y : baseHeight
            output.append(WindowRect(x: rect.x, y: y, width: rect.width, height: height))
            y += height + gap
        }

        return output
    }

    private func externalDisplay(from displays: [DisplayInfo]) -> DisplayInfo? {
        displays
            .filter { !$0.isBuiltin }
            .max { lhs, rhs in
                (lhs.rect.x, lhs.rect.width) < (rhs.rect.x, rhs.rect.width)
            }
    }

    private func builtinDisplay(from displays: [DisplayInfo]) -> DisplayInfo? {
        displays.first(where: \.isBuiltin)
    }
}
