import XCTest
@testable import ParallelViewCore

final class LayoutPlannerTests: XCTestCase {
    private let planner = LayoutPlanner(topInset: 0, gap: 0)

    func testExternalAutoOneWindowUsesLeftHalf() throws {
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)

        let slots = try planner.slots(display: display, count: 1, mode: .auto)

        XCTAssertEqual(slots, [
            WindowRect(x: 0, y: 0, width: 1500, height: 1800)
        ])
    }

    func testExternalAutoSixUsesThirdsWithLowerSlotsLeftToRight() throws {
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)

        let slots = try planner.slots(display: display, count: 6, mode: .auto)

        XCTAssertEqual(slots, [
            WindowRect(x: 0, y: 0, width: 1000, height: 900),
            WindowRect(x: 1000, y: 0, width: 1000, height: 900),
            WindowRect(x: 2000, y: 0, width: 1000, height: 900),
            WindowRect(x: 0, y: 900, width: 1000, height: 900),
            WindowRect(x: 1000, y: 900, width: 1000, height: 900),
            WindowRect(x: 2000, y: 900, width: 1000, height: 900)
        ])
    }

    func testInternalAutoLayouts() throws {
        let display = DisplayInfo(id: 1, index: 0, rect: WindowRect(x: 0, y: 0, width: 1440, height: 900), isBuiltin: true)

        XCTAssertEqual(try planner.slots(display: display, count: 1, mode: .auto), [
            WindowRect(x: 0, y: 0, width: 1440, height: 900)
        ])
        XCTAssertEqual(try planner.slots(display: display, count: 2, mode: .auto), [
            WindowRect(x: 0, y: 0, width: 720, height: 900),
            WindowRect(x: 720, y: 0, width: 720, height: 900)
        ])
        XCTAssertEqual(try planner.slots(display: display, count: 4, mode: .auto), [
            WindowRect(x: 0, y: 0, width: 720, height: 450),
            WindowRect(x: 0, y: 450, width: 720, height: 450),
            WindowRect(x: 720, y: 0, width: 720, height: 450),
            WindowRect(x: 720, y: 450, width: 720, height: 450)
        ])
    }

    func testInternalRejectsMoreThanFour() {
        let display = DisplayInfo(id: 1, index: 0, rect: WindowRect(x: 0, y: 0, width: 1440, height: 900), isBuiltin: true)

        XCTAssertThrowsError(try planner.slots(display: display, count: 5, mode: .auto)) { error in
            XCTAssertEqual(error as? LayoutError, .internalWindowLimit(5))
        }
    }

    func testManualTwoThirdModes() throws {
        let display = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 0, y: 0, width: 3000, height: 1800), isBuiltin: false)

        XCTAssertEqual(try planner.slots(display: display, count: 2, mode: .twoThirdLeft), [
            WindowRect(x: 0, y: 0, width: 2000, height: 1800),
            WindowRect(x: 2000, y: 0, width: 1000, height: 1800)
        ])
        XCTAssertEqual(try planner.slots(display: display, count: 2, mode: .twoThirdRight), [
            WindowRect(x: 0, y: 0, width: 1000, height: 1800),
            WindowRect(x: 1000, y: 0, width: 2000, height: 1800)
        ])
    }

    func testBothDisplaysFillExternalThenBuiltinThenExternalAgain() throws {
        let builtin = DisplayInfo(id: 1, index: 0, rect: WindowRect(x: 0, y: 0, width: 1440, height: 900), isBuiltin: true)
        let external = DisplayInfo(id: 2, index: 1, rect: WindowRect(x: 1440, y: 0, width: 3000, height: 1800), isBuiltin: false)

        let fiveSlots = try planner.plannedSlots(displays: [builtin, external], count: 5, mode: .auto, target: .both)
        XCTAssertEqual(fiveSlots.filter { !$0.display.isBuiltin }.count, 3)
        XCTAssertEqual(fiveSlots.filter { $0.display.isBuiltin }.count, 2)

        let eightSlots = try planner.plannedSlots(displays: [builtin, external], count: 8, mode: .auto, target: .both)
        XCTAssertEqual(eightSlots.filter { !$0.display.isBuiltin }.count, 6)
        XCTAssertEqual(eightSlots.filter { $0.display.isBuiltin }.count, 2)
    }

    func testDisplayTargetSingleDisplayFallbacks() throws {
        let builtin = DisplayInfo(id: 1, index: 0, rect: WindowRect(x: 0, y: 0, width: 1440, height: 900), isBuiltin: true)

        let slots = try planner.plannedSlots(displays: [builtin], count: 3, mode: .auto, target: .external)

        XCTAssertEqual(slots.count, 3)
        XCTAssertTrue(slots.allSatisfy(\.display.isBuiltin))
    }
}
