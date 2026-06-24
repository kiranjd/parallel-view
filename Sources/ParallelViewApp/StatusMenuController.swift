import AppKit
import ParallelViewCore
import Foundation

protocol StatusMenuControllerDelegate: AnyObject {
    func togglePaused()
    func reflowNow()
    func setLayoutMode(_ mode: LayoutMode)
    func setDisplayTarget(_ target: DisplayTarget)
    func setAutoReflow(_ enabled: Bool)
    func setOpenNewThreadWindows(_ enabled: Bool)
    func setBlockSidebarHover(_ enabled: Bool)
    func handleAccessibility()
    func quit()
}

final class StatusMenuController {
    weak var delegate: StatusMenuControllerDelegate?

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let statusItemLabel = NSMenuItem(title: "Starting", action: nil, keyEquivalent: "")
    private let previewView = LayoutPreviewView(frame: NSRect(x: 0, y: 0, width: 292, height: 226))
    private let accessibilityItem = NSMenuItem(title: "Accessibility...", action: #selector(handleAccessibility), keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(togglePaused), keyEquivalent: "")
    private let reflowItem = NSMenuItem(title: "Reflow Now", action: #selector(reflowNow), keyEquivalent: "r")
    private let autoReflowItem = NSMenuItem(title: "Auto Reflow", action: #selector(toggleAutoReflow), keyEquivalent: "")
    private let openThreadItem = NSMenuItem(title: "Open Window For New Thread", action: #selector(toggleOpenNewThreadWindows), keyEquivalent: "")
    private let blockSidebarHoverItem = NSMenuItem(title: "Block Sidebar Hover", action: #selector(toggleBlockSidebarHover), keyEquivalent: "")
    private var latestSnapshot = MenuSnapshot(status: "Starting", trusted: false, state: ManagerState(), displayCount: 0, windowCount: 0)

    init() {
        statusItem.button?.title = "PV"
        statusItemLabel.isEnabled = false
        menu.addItem(statusItemLabel)
        previewView.onDisplayTarget = { [weak self] target in
            self?.delegate?.setDisplayTarget(target)
        }
        previewView.onLayoutMode = { [weak self] mode in
            self?.delegate?.setLayoutMode(mode)
        }

        let previewItem = NSMenuItem()
        previewItem.view = previewView
        menu.addItem(previewItem)
        menu.addItem(.separator())

        for item in [accessibilityItem, pauseItem, reflowItem] {
            item.target = self
            menu.addItem(item)
        }

        menu.addItem(.separator())

        for item in [autoReflowItem, openThreadItem, blockSidebarHoverItem] {
            item.target = self
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    func update(snapshot: MenuSnapshot) {
        latestSnapshot = snapshot
        statusItem.button?.title = snapshot.trusted ? "PV" : "PV!"
        statusItemLabel.title = snapshot.status
        accessibilityItem.title = snapshot.trusted ? "Accessibility: Granted" : "Accessibility..."
        pauseItem.title = snapshot.state.paused ? "Resume" : "Pause"
        pauseItem.state = snapshot.state.paused ? .on : .off

        autoReflowItem.state = snapshot.state.autoReflow ? .on : .off
        openThreadItem.state = snapshot.state.openNewThreadWindows ? .on : .off
        blockSidebarHoverItem.state = snapshot.state.blockSidebarHover ? .on : .off

        previewView.update(snapshot: snapshot)
    }

    @objc private func togglePaused() {
        delegate?.togglePaused()
    }

    @objc private func reflowNow() {
        delegate?.reflowNow()
    }

    @objc private func handleAccessibility() {
        delegate?.handleAccessibility()
    }

    @objc private func toggleAutoReflow() {
        delegate?.setAutoReflow(!latestSnapshot.state.autoReflow)
    }

    @objc private func toggleOpenNewThreadWindows() {
        delegate?.setOpenNewThreadWindows(!latestSnapshot.state.openNewThreadWindows)
    }

    @objc private func toggleBlockSidebarHover() {
        delegate?.setBlockSidebarHover(!latestSnapshot.state.blockSidebarHover)
    }

    @objc private func quit() {
        delegate?.quit()
    }
}

final class LayoutPreviewView: NSView {
    var onDisplayTarget: ((DisplayTarget) -> Void)?
    var onLayoutMode: ((LayoutMode) -> Void)?

    private var snapshot = MenuSnapshot(status: "Starting", trusted: false, state: ManagerState(), displayCount: 0, windowCount: 0)
    private let planner = LayoutPlanner(topInset: 0, gap: 3)
    private var displayRects: [(DisplayTarget, NSRect)] = []
    private var layoutRects: [(LayoutMode, NSRect)] = []

    func update(snapshot: MenuSnapshot) {
        self.snapshot = snapshot
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let hit = displayRects.first(where: { $0.1.contains(point) }) {
            onDisplayTarget?(hit.0)
            return
        }
        if let hit = layoutRects.first(where: { $0.1.contains(point) }) {
            onLayoutMode?(hit.0)
            return
        }
    }

    override func resetCursorRects() {
        for rect in displayRects.map(\.1) + layoutRects.map(\.1) {
            addCursorRect(rect, cursor: .pointingHand)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        displayRects = []
        layoutRects = []

        NSColor.windowBackgroundColor.setFill()
        bounds.fill()

        drawSegmentedDisplayControl()

        let externalRect = NSRect(x: 14, y: 78, width: 172, height: 86)
        let builtinRect = NSRect(x: 204, y: 94, width: 72, height: 54)

        let displays = [
            DisplayInfo(id: 2, index: 1, rect: WindowRect(x: Int(externalRect.minX), y: Int(externalRect.minY), width: Int(externalRect.width), height: Int(externalRect.height)), isBuiltin: false),
            DisplayInfo(id: 1, index: 0, rect: WindowRect(x: Int(builtinRect.minX), y: Int(builtinRect.minY), width: Int(builtinRect.width), height: Int(builtinRect.height)), isBuiltin: true)
        ]

        let sampleCount = previewCount(for: snapshot.state.displayTarget)
        let planned = (try? planner.plannedSlots(
            displays: displays,
            count: sampleCount,
            mode: snapshot.state.layoutMode,
            target: snapshot.state.displayTarget
        )) ?? []

        drawDisplay(externalRect, active: snapshot.state.displayTarget != .builtin, label: "External")
        drawDisplay(builtinRect, active: snapshot.state.displayTarget != .external, label: "Mac")

        for (index, slot) in planned.enumerated() {
            let rect = NSRect(x: slot.rect.x, y: slot.rect.y, width: slot.rect.width, height: slot.rect.height).insetBy(dx: 2, dy: 2)
            let path = NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3)
            NSColor.systemTeal.withAlphaComponent(0.76).setFill()
            path.fill()
            NSColor.white.withAlphaComponent(0.55).setStroke()
            path.lineWidth = 1
            path.stroke()
            drawText("\(index + 1)", in: rect, color: .white, size: 10, centered: true)
        }

        drawLayoutControl()
    }

    private func previewCount(for target: DisplayTarget) -> Int {
        if snapshot.windowCount > 0 {
            return min(snapshot.windowCount, target == .both ? 8 : target == .builtin ? 4 : 6)
        }
        return target == .both ? 5 : target == .builtin ? 2 : 3
    }

    private func drawSegmentedDisplayControl() {
        let segments: [(DisplayTarget, String)] = [
            (.external, "External"),
            (.both, "Both"),
            (.builtin, "Mac")
        ]
        drawSegments(
            segments: segments,
            selected: snapshot.state.displayTarget,
            frame: NSRect(x: 12, y: bounds.height - 42, width: bounds.width - 24, height: 28)
        ) { target, rect in
            displayRects.append((target, rect))
        }
    }

    private func drawLayoutControl() {
        let modes: [(LayoutMode, String)] = [
            (.auto, "Auto"),
            (.halves, "1/2"),
            (.thirds, "1/3"),
            (.twoThirdLeft, "2L"),
            (.twoThirdRight, "2R"),
            (.six, "6")
        ]
        drawSegments(
            segments: modes,
            selected: snapshot.state.layoutMode,
            frame: NSRect(x: 12, y: 16, width: bounds.width - 24, height: 28)
        ) { mode, rect in
            layoutRects.append((mode, rect))
        }
    }

    private func drawSegments<T: Equatable>(
        segments: [(T, String)],
        selected: T,
        frame: NSRect,
        record: (T, NSRect) -> Void
    ) {
        let outer = NSBezierPath(roundedRect: frame, xRadius: 7, yRadius: 7)
        NSColor.controlBackgroundColor.setFill()
        outer.fill()
        NSColor.separatorColor.setStroke()
        outer.lineWidth = 1
        outer.stroke()

        let width = frame.width / CGFloat(segments.count)
        for (index, segment) in segments.enumerated() {
            let rect = NSRect(x: frame.minX + CGFloat(index) * width, y: frame.minY, width: width, height: frame.height)
                .insetBy(dx: 2, dy: 2)
            record(segment.0, rect)

            if segment.0 == selected {
                let selectedPath = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
                NSColor.systemTeal.withAlphaComponent(0.82).setFill()
                selectedPath.fill()
            }

            drawText(
                segment.1,
                in: NSRect(x: rect.minX, y: rect.minY + 6, width: rect.width, height: 14),
                color: segment.0 == selected ? .white : .labelColor,
                size: 10,
                centered: true
            )
        }
    }

    private func drawDisplay(_ rect: NSRect, active: Bool, label: String) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
        (active ? NSColor.controlBackgroundColor : NSColor.controlBackgroundColor.withAlphaComponent(0.35)).setFill()
        path.fill()
        (active ? NSColor.separatorColor : NSColor.separatorColor.withAlphaComponent(0.5)).setStroke()
        path.lineWidth = 1
        path.stroke()
        drawText(label, in: NSRect(x: rect.minX, y: rect.maxY + 3, width: rect.width, height: 12), color: .tertiaryLabelColor, size: 9, centered: true)
    }

    private func drawText(_ text: String, in rect: NSRect, color: NSColor, size: CGFloat, centered: Bool = false) {
        let style = NSMutableParagraphStyle()
        style.alignment = centered ? .center : .left
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: .medium),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        text.draw(in: rect, withAttributes: attributes)
    }
}
