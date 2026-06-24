import AppKit
import ParallelViewCore
import Foundation

struct MenuSnapshot {
    var status: String
    var trusted: Bool
    var state: ManagerState
    var displayCount: Int
    var windowCount: Int
}

final class WindowCoordinator {
    private let ax = AccessibilityWindowService()
    private let displays = DisplayProvider()
    private let planner = LayoutPlanner(topInset: 0, gap: 2)
    private let optimizer = ExecutiveLayoutOptimizer()
    private let resolver = AssignmentResolver()
    private let hoverShield = SidebarHoverShield()
    private let threads = ThreadDBReader()
    private let store = StateStore()
    private var state: ManagerState
    private var timer: Timer?
    private var lastWindowCount: Int?
    private var statusCallback: ((MenuSnapshot) -> Void)?

    init(statusCallback: ((MenuSnapshot) -> Void)? = nil) {
        self.state = store.load()
        self.statusCallback = statusCallback

        if let latest = threads.latestThread() {
            state.latestThreadID = latest.id
            if state.groupOrder.isEmpty {
                state.groupOrder = [latest.cwd]
            }
            store.save(state)
        }
    }

    func start() {
        reflow(reason: "Start")
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func runOnce() -> String {
        reflow(reason: "One Shot")
    }

    func togglePaused() {
        state.paused.toggle()
        store.save(state)
        publish(status: state.paused ? "Paused" : "Running")
    }

    func setLayoutMode(_ mode: LayoutMode) {
        state.layoutMode = mode
        store.save(state)
        reflow(reason: "Layout \(mode.menuTitle)")
    }

    func setDisplayTarget(_ target: DisplayTarget) {
        state.displayTarget = target
        store.save(state)
        reflow(reason: target.title)
    }

    func setAutoReflow(_ enabled: Bool) {
        state.autoReflow = enabled
        store.save(state)
        if enabled {
            reflow(reason: "Auto Reflow")
        } else {
            publish(status: "Auto reflow off")
        }
    }

    func setOpenNewThreadWindows(_ enabled: Bool) {
        state.openNewThreadWindows = enabled
        store.save(state)
        publish(status: enabled ? "New thread windows on" : "New thread windows off")
    }

    func setBlockSidebarHover(_ enabled: Bool) {
        state.blockSidebarHover = enabled
        store.save(state)
        hoverShield.update(windows: ax.codexWindows().map(\.model), enabled: enabled)
        publish(status: enabled ? "Sidebar hover blocked" : "Sidebar hover allowed")
    }

    func reflowNow() {
        reflow(reason: "Manual")
    }

    func handleAccessibility() {
        ax.requestTrustPrompt()
        if !ax.isTrusted {
            ax.openAccessibilitySettings()
        }
        publish(status: ax.isTrusted ? "Running" : "Grant Accessibility")
    }

    func openAccessibilitySettings() {
        ax.openAccessibilitySettings()
    }

    private func tick() {
        guard !state.paused else {
            publish(status: "Paused")
            return
        }

        if let latest = threads.latestThread(), latest.id != state.latestThreadID {
            resolver.noteNewThread(latest, state: &state)
            store.save(state)
            if state.openNewThreadWindows {
                ax.openNewCodexWindow()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                    self?.reflow(reason: "New Thread")
                }
            } else if state.autoReflow {
                reflow(reason: "New Thread")
            } else {
                publish(status: "New thread noted")
            }
            return
        }

        let count = ax.codexWindows().count
        hoverShield.update(windows: ax.codexWindows().map(\.model), enabled: state.blockSidebarHover)
        if lastWindowCount == nil {
            lastWindowCount = count
        } else if count != lastWindowCount && state.autoReflow {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.reflow(reason: "Window Count")
            }
        } else {
            publish(status: statusText(windowCount: count))
        }
    }

    @discardableResult
    private func reflow(reason: String) -> String {
        guard ax.isTrusted else {
            publish(status: "Grant Accessibility")
            return "Accessibility permission needed"
        }

        let axWindows = ax.codexWindows()
        lastWindowCount = axWindows.count
        hoverShield.update(windows: axWindows.map(\.model), enabled: state.blockSidebarHover)
        guard !axWindows.isEmpty else {
            state.assignments = []
            store.save(state)
            hoverShield.hideAll()
            publish(status: "No Codex windows")
            return "No Codex windows"
        }

        do {
            let displayList = displays.displays()
            let limit = planner.maxWindowCount(displays: displayList, target: state.displayTarget)
            let sortedAXWindows = axWindows.sorted { lhs, rhs in
                (lhs.model.rect.x, lhs.model.rect.y, lhs.model.index) < (rhs.model.rect.x, rhs.model.rect.y, rhs.model.index)
            }
            let windowsToManage = Array(sortedAXWindows.prefix(limit))
            let fallbackCWD = threads.latestThread()?.cwd ?? state.groupOrder.first ?? ""
            let previousAssignments = state.assignments
            var localState = state
            let ordered = resolver.resolvedWindows(
                current: windowsToManage.map(\.model),
                state: &localState,
                fallbackCWD: fallbackCWD
            )
            state = localState

            let slots = try planner.plannedSlots(
                displays: displayList,
                count: ordered.count,
                mode: state.layoutMode,
                target: state.displayTarget
            )
            let axByIndex = Dictionary(uniqueKeysWithValues: windowsToManage.map { ($0.model.index, $0) })
            let optimized = optimizer.assign(
                windows: ordered,
                slots: slots,
                previousAssignments: previousAssignments
            )
            let assignments = optimized.compactMap { optimizedSlot -> (AXManagedWindow, WindowRect)? in
                guard let axWindow = axByIndex[optimizedSlot.window.index] else { return nil }
                if axWindow.model.rect.isClose(to: optimizedSlot.slot.rect) {
                    return nil
                }
                return (axWindow, optimizedSlot.slot.rect)
            }

            ax.apply(assignments)
            hoverShield.update(
                windows: optimized.map {
                    ManagedWindow(index: $0.window.index, rect: $0.slot.rect, focused: $0.window.focused)
                },
                enabled: state.blockSidebarHover
            )
            state.assignments = optimized.map { optimizedSlot in
                WindowAssignment(
                    windowIndex: optimizedSlot.window.index,
                    rect: optimizedSlot.slot.rect,
                    cwd: optimizedSlot.cwd
                )
            }
            store.save(state)

            let unmanaged = max(0, axWindows.count - windowsToManage.count)
            let suffix = unmanaged > 0 ? ", \(unmanaged) unmanaged" : ""
            let text = "\(reason): \(assignments.count) changed, no overlaps\(suffix)"
            publish(status: text)
            return text
        } catch {
            publish(status: "\(error)")
            return "\(error)"
        }
    }

    private func statusText(windowCount: Int) -> String {
        windowCount == 1 ? "Running: 1 window" : "Running: \(windowCount) windows"
    }

    private func publish(status: String) {
        statusCallback?(
            MenuSnapshot(
                status: status,
                trusted: ax.isTrusted,
                state: state,
                displayCount: displays.displays().count,
                windowCount: ax.codexWindows().count
            )
        )
    }
}
