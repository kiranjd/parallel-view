import ParallelViewCore
import Foundation

enum LocalTestMode {
    static func run() -> Int32 {
        let planner = LayoutPlanner()
        let external = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)
        let internalDisplay = DisplayInfo(id: 1, index: 0, rect: WindowRect(x: 0, y: 0, width: 1440, height: 900), isBuiltin: true)

        do {
            let externalSix = try planner.slots(display: external, count: 6, mode: .auto)
            let internalFour = try planner.slots(display: internalDisplay, count: 4, mode: .auto)
            guard externalSix.count == 6, internalFour.count == 4 else { return 1 }

            let resolver = AssignmentResolver()
            var state = ManagerState(groupOrder: ["/example/other-project"])
            resolver.noteNewThread(
                CodexThread(id: "local-thread", cwd: "/example/project", createdAtMS: 1),
                state: &state
            )
            guard state.pendingCWD == "/example/project", state.groupOrder.first == "/example/project" else {
                return 1
            }

            let optimizer = ExecutiveLayoutOptimizer()
            let slots = [
                PlannedSlot(display: external, rect: WindowRect(x: 0, y: 0, width: 1000, height: 1800)),
                PlannedSlot(display: external, rect: WindowRect(x: 1000, y: 0, width: 1000, height: 1800)),
                PlannedSlot(display: external, rect: WindowRect(x: 2000, y: 0, width: 1000, height: 1800))
            ]
            let overlapped = [
                (ManagedWindow(index: 1, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a"),
                (ManagedWindow(index: 2, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a"),
                (ManagedWindow(index: 3, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: true), "/a")
            ]
            let previous = [
                WindowAssignment(windowIndex: 1, rect: slots[0].rect, cwd: "/a"),
                WindowAssignment(windowIndex: 2, rect: slots[1].rect, cwd: "/a"),
                WindowAssignment(windowIndex: 3, rect: slots[2].rect, cwd: "/a")
            ]
            let optimized = optimizer.assign(windows: overlapped, slots: slots, previousAssignments: previous)
            guard optimized.map(\.slot.rect) == slots.map(\.rect), !optimizer.hasOverlaps(optimized.map(\.slot.rect)) else {
                return 1
            }

            print("local-test ok")
            print("external-six \(externalSix)")
            print("internal-four \(internalFour)")
            print("new-thread-simulation cwd=\(state.pendingCWD ?? "")")
            print("stable-optimizer ok")
            return 0
        } catch {
            print("local-test failed: \(error)")
            return 1
        }
    }
}
