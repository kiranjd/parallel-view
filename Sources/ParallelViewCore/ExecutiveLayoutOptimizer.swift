import Foundation

public struct OptimizedWindowSlot: Equatable {
    public var window: ManagedWindow
    public var cwd: String
    public var slot: PlannedSlot

    public init(window: ManagedWindow, cwd: String, slot: PlannedSlot) {
        self.window = window
        self.cwd = cwd
        self.slot = slot
    }
}

public struct ExecutiveLayoutOptimizer {
    public init() {}

    public func assign(
        windows: [(ManagedWindow, String)],
        slots: [PlannedSlot],
        previousAssignments: [WindowAssignment]
    ) -> [OptimizedWindowSlot] {
        let count = min(windows.count, slots.count)
        guard count > 0 else { return [] }

        let windows = Array(windows.prefix(count))
        let slots = Array(slots.prefix(count))
        let previousByIndex = Dictionary(uniqueKeysWithValues: previousAssignments.map { ($0.windowIndex, $0.rect) })

        var bestCost = Double.greatestFiniteMagnitude
        var best: [(Int, Int)] = []
        var usedSlots = Set<Int>()
        var current: [(Int, Int)] = []

        func search(windowIndex: Int, runningCost: Double) {
            if runningCost >= bestCost { return }
            if windowIndex == count {
                bestCost = runningCost
                best = current
                return
            }

            for slotIndex in 0..<count where !usedSlots.contains(slotIndex) {
                usedSlots.insert(slotIndex)
                current.append((windowIndex, slotIndex))

                let cost = placementCost(
                    window: windows[windowIndex].0,
                    desiredOrder: windowIndex,
                    slot: slots[slotIndex],
                    slotOrder: slotIndex,
                    previousRect: previousByIndex[windows[windowIndex].0.index]
                )
                search(windowIndex: windowIndex + 1, runningCost: runningCost + cost)

                current.removeLast()
                usedSlots.remove(slotIndex)
            }
        }

        search(windowIndex: 0, runningCost: 0)

        return best
            .sorted { $0.1 < $1.1 }
            .map { windowIndex, slotIndex in
                OptimizedWindowSlot(window: windows[windowIndex].0, cwd: windows[windowIndex].1, slot: slots[slotIndex])
            }
    }

    public func hasOverlaps(_ rects: [WindowRect]) -> Bool {
        for lhs in 0..<rects.count {
            for rhs in (lhs + 1)..<rects.count where rects[lhs].overlapArea(with: rects[rhs]) > 0 {
                return true
            }
        }
        return false
    }

    private func placementCost(
        window: ManagedWindow,
        desiredOrder: Int,
        slot: PlannedSlot,
        slotOrder: Int,
        previousRect: WindowRect?
    ) -> Double {
        let anchor = previousRect ?? window.rect
        let distance = squaredDistance(anchor.center, slot.rect.center)
        let orderPenalty = Double(abs(desiredOrder - slotOrder)) * 25_000
        return distance + orderPenalty
    }

    private func squaredDistance(_ lhs: (x: Double, y: Double), _ rhs: (x: Double, y: Double)) -> Double {
        let dx = lhs.x - rhs.x
        let dy = lhs.y - rhs.y
        return dx * dx + dy * dy
    }
}
