import XCTest
@testable import ParallelViewCore

final class AssignmentResolverTests: XCTestCase {
    func testPendingThreadCWDIsAssignedToNewWindowAndMovedFirst() {
        let resolver = AssignmentResolver()
        var state = ManagerState(
            pendingCWD: "/example/project",
            groupOrder: ["/example/other-project"],
            assignments: [
                WindowAssignment(
                    windowIndex: 1,
                    rect: WindowRect(x: 0, y: 0, width: 500, height: 500),
                    cwd: "/example/other-project"
                )
            ]
        )
        let windows = [
            ManagedWindow(index: 1, rect: WindowRect(x: 0, y: 0, width: 500, height: 500), focused: false),
            ManagedWindow(index: 2, rect: WindowRect(x: 500, y: 0, width: 500, height: 500), focused: true)
        ]

        let resolved = resolver.resolvedWindows(current: windows, state: &state, fallbackCWD: "/tmp")

        XCTAssertNil(state.pendingCWD)
        XCTAssertEqual(Set(resolved.map(\.1)), [
            "/example/project",
            "/example/other-project"
        ])
        XCTAssertEqual(state.assignments.count, 2)
    }

    func testNewThreadMovesCWDToFrontOfGroupOrder() {
        let resolver = AssignmentResolver()
        var state = ManagerState(groupOrder: ["/a", "/b"])

        resolver.noteNewThread(CodexThread(id: "t1", cwd: "/b", createdAtMS: 1), state: &state)

        XCTAssertEqual(state.pendingCWD, "/b")
        XCTAssertEqual(state.groupOrder, ["/b", "/a"])
    }
}
