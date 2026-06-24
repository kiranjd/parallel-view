import Foundation

public struct WindowAssignment: Codable, Equatable {
    public var windowIndex: Int
    public var rect: WindowRect
    public var cwd: String

    public init(windowIndex: Int, rect: WindowRect, cwd: String) {
        self.windowIndex = windowIndex
        self.rect = rect
        self.cwd = cwd
    }
}

public struct ManagerState: Codable, Equatable {
    public var paused: Bool
    public var layoutMode: LayoutMode
    public var displayTarget: DisplayTarget
    public var autoReflow: Bool
    public var openNewThreadWindows: Bool
    public var blockSidebarHover: Bool
    public var latestThreadID: String?
    public var pendingCWD: String?
    public var groupOrder: [String]
    public var assignments: [WindowAssignment]

    public init(
        paused: Bool = false,
        layoutMode: LayoutMode = .auto,
        displayTarget: DisplayTarget = .external,
        autoReflow: Bool = true,
        openNewThreadWindows: Bool = true,
        blockSidebarHover: Bool = true,
        latestThreadID: String? = nil,
        pendingCWD: String? = nil,
        groupOrder: [String] = [],
        assignments: [WindowAssignment] = []
    ) {
        self.paused = paused
        self.layoutMode = layoutMode
        self.displayTarget = displayTarget
        self.autoReflow = autoReflow
        self.openNewThreadWindows = openNewThreadWindows
        self.blockSidebarHover = blockSidebarHover
        self.latestThreadID = latestThreadID
        self.pendingCWD = pendingCWD
        self.groupOrder = groupOrder
        self.assignments = assignments
    }
}

public struct AssignmentResolver {
    public init() {}

    public func resolvedWindows(
        current windows: [ManagedWindow],
        state: inout ManagerState,
        fallbackCWD: String
    ) -> [(ManagedWindow, String)] {
        guard !windows.isEmpty else {
            state.assignments = []
            return []
        }

        let previousByIndex = Dictionary(uniqueKeysWithValues: state.assignments.map { ($0.windowIndex, $0) })
        let focusedCWD = focusedGroup(windows: windows, assignments: state.assignments)
        let sortedWindows = windows.sorted { lhs, rhs in
            (lhs.rect.x, lhs.rect.y, lhs.index) < (rhs.rect.x, rhs.rect.y, rhs.index)
        }

        var usedPending = false
        var resolved: [(ManagedWindow, String)] = []

        for window in sortedWindows {
            let cwd: String
            if let previous = previousByIndex[window.index] {
                cwd = previous.cwd
            } else if let pending = state.pendingCWD, !usedPending {
                cwd = pending
                usedPending = true
            } else if let nearest = nearestAssignment(to: window, assignments: state.assignments) {
                cwd = nearest.cwd
            } else if let focusedCWD {
                cwd = focusedCWD
            } else {
                cwd = fallbackCWD
            }

            resolved.append((window, cwd))
        }

        if usedPending {
            state.pendingCWD = nil
        }

        state.assignments = resolved.map { WindowAssignment(windowIndex: $0.0.index, rect: $0.0.rect, cwd: $0.1) }
        repairGroupOrder(state: &state, seenCWDs: resolved.map(\.1))
        return sortForColocation(resolved, groupOrder: state.groupOrder)
    }

    public func noteNewThread(_ thread: CodexThread, state: inout ManagerState) {
        state.latestThreadID = thread.id
        state.pendingCWD = thread.cwd
        state.groupOrder.removeAll { $0 == thread.cwd }
        state.groupOrder.insert(thread.cwd, at: 0)
    }

    private func focusedGroup(windows: [ManagedWindow], assignments: [WindowAssignment]) -> String? {
        guard let focused = windows.first(where: \.focused) else { return nil }
        return assignments.first(where: { $0.windowIndex == focused.index })?.cwd
    }

    private func nearestAssignment(to window: ManagedWindow, assignments: [WindowAssignment]) -> WindowAssignment? {
        assignments.min { lhs, rhs in
            distanceSquared(lhs.rect.center, window.rect.center) < distanceSquared(rhs.rect.center, window.rect.center)
        }
    }

    private func distanceSquared(_ lhs: (x: Double, y: Double), _ rhs: (x: Double, y: Double)) -> Double {
        let dx = lhs.x - rhs.x
        let dy = lhs.y - rhs.y
        return dx * dx + dy * dy
    }

    private func repairGroupOrder(state: inout ManagerState, seenCWDs: [String]) {
        for cwd in seenCWDs where !state.groupOrder.contains(cwd) {
            state.groupOrder.append(cwd)
        }
        let seen = Set(seenCWDs)
        state.groupOrder = state.groupOrder.filter { seen.contains($0) }
    }

    private func sortForColocation(
        _ resolved: [(ManagedWindow, String)],
        groupOrder: [String]
    ) -> [(ManagedWindow, String)] {
        let order = Dictionary(uniqueKeysWithValues: groupOrder.enumerated().map { ($0.element, $0.offset) })
        return resolved.sorted { lhs, rhs in
            let leftOrder = order[lhs.1] ?? Int.max
            let rightOrder = order[rhs.1] ?? Int.max
            if leftOrder != rightOrder { return leftOrder < rightOrder }
            return (lhs.0.rect.x, lhs.0.rect.y, lhs.0.index) < (rhs.0.rect.x, rhs.0.rect.y, rhs.0.index)
        }
    }
}
