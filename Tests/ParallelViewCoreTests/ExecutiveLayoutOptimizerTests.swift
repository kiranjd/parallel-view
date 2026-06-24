import XCTest
@testable import ParallelViewCore

final class ExecutiveLayoutOptimizerTests: XCTestCase {
    func testOptimizerProducesNonOverlappingSlotsFromOverlappingWindows() {
        let optimizer = ExecutiveLayoutOptimizer()
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)
        let windows = [
            (ManagedWindow(index: 1, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a"),
            (ManagedWindow(index: 2, rect: WindowRect(x: 120, y: 120, width: 900, height: 900), focused: true), "/a"),
            (ManagedWindow(index: 3, rect: WindowRect(x: 140, y: 140, width: 900, height: 900), focused: false), "/a")
        ]
        let slots = [
            PlannedSlot(display: display, rect: WindowRect(x: 0, y: 0, width: 1000, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 1008, y: 0, width: 984, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 2000, y: 0, width: 1000, height: 1800))
        ]

        let optimized = optimizer.assign(windows: windows, slots: slots, previousAssignments: [])

        XCTAssertEqual(optimized.count, 3)
        XCTAssertFalse(optimizer.hasOverlaps(optimized.map(\.slot.rect)))
    }

    func testOptimizerUsesPreviousGoodSlotWhenCurrentWindowsOverlap() {
        let optimizer = ExecutiveLayoutOptimizer()
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)
        let slots = [
            PlannedSlot(display: display, rect: WindowRect(x: 0, y: 0, width: 1000, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 1000, y: 0, width: 1000, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 2000, y: 0, width: 1000, height: 1800))
        ]
        let windows = [
            (ManagedWindow(index: 1, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a"),
            (ManagedWindow(index: 2, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a"),
            (ManagedWindow(index: 3, rect: WindowRect(x: 100, y: 100, width: 900, height: 900), focused: false), "/a")
        ]
        let previous = [
            WindowAssignment(windowIndex: 1, rect: slots[2].rect, cwd: "/a"),
            WindowAssignment(windowIndex: 2, rect: slots[0].rect, cwd: "/a"),
            WindowAssignment(windowIndex: 3, rect: slots[1].rect, cwd: "/a")
        ]

        let optimized = optimizer.assign(windows: windows, slots: slots, previousAssignments: previous)
        let slotByWindow = Dictionary(uniqueKeysWithValues: optimized.map { ($0.window.index, $0.slot.rect) })

        XCTAssertEqual(slotByWindow[1], slots[2].rect)
        XCTAssertEqual(slotByWindow[2], slots[0].rect)
        XCTAssertEqual(slotByWindow[3], slots[1].rect)
    }

    func testFocusedWindowDoesNotReshufflePreviousPlacement() {
        let optimizer = ExecutiveLayoutOptimizer()
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)
        let slots = [
            PlannedSlot(display: display, rect: WindowRect(x: 0, y: 0, width: 1000, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 1000, y: 0, width: 1000, height: 1800)),
            PlannedSlot(display: display, rect: WindowRect(x: 2000, y: 0, width: 1000, height: 1800))
        ]
        let windows = [
            (ManagedWindow(index: 1, rect: slots[0].rect, focused: false), "/a"),
            (ManagedWindow(index: 2, rect: slots[1].rect, focused: false), "/a"),
            (ManagedWindow(index: 3, rect: slots[2].rect, focused: true), "/a")
        ]
        let previous = [
            WindowAssignment(windowIndex: 1, rect: slots[0].rect, cwd: "/a"),
            WindowAssignment(windowIndex: 2, rect: slots[1].rect, cwd: "/a"),
            WindowAssignment(windowIndex: 3, rect: slots[2].rect, cwd: "/a")
        ]

        let optimized = optimizer.assign(windows: windows, slots: slots, previousAssignments: previous)
        let slotByWindow = Dictionary(uniqueKeysWithValues: optimized.map { ($0.window.index, $0.slot.rect) })

        XCTAssertEqual(slotByWindow[1], slots[0].rect)
        XCTAssertEqual(slotByWindow[2], slots[1].rect)
        XCTAssertEqual(slotByWindow[3], slots[2].rect)
    }
}
