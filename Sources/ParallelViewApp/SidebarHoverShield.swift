import AppKit
import ParallelViewCore
import Foundation

final class SidebarHoverShield {
    private var panels: [NSPanel] = []
    private let width: CGFloat = 10
    private let toolbarAllowance: CGFloat = 56

    func update(windows: [ManagedWindow], enabled: Bool) {
        guard enabled else {
            hideAll()
            return
        }

        while panels.count < windows.count {
            panels.append(makePanel())
        }
        while panels.count > windows.count {
            panels.removeLast().close()
        }

        for (panel, window) in zip(panels, windows) {
            let rect = shieldRect(for: window.rect)
            panel.setFrame(rect, display: true)
            if !panel.isVisible {
                panel.orderFrontRegardless()
            }
        }
    }

    func hideAll() {
        for panel in panels {
            panel.orderOut(nil)
        }
    }

    private func shieldRect(for window: WindowRect) -> NSRect {
        let top = NSScreen.screens
            .map { $0.frame.origin.y + $0.frame.height }
            .max() ?? 0
        let height = max(1, CGFloat(window.height) - toolbarAllowance)
        let cocoaY = top - CGFloat(window.y) - toolbarAllowance - height

        return NSRect(
            x: CGFloat(window.x),
            y: cocoaY,
            width: width,
            height: height
        )
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = false
        panel.hidesOnDeactivate = false
        panel.contentView = ShieldView(frame: .zero)
        return panel
    }
}

private final class ShieldView: NSView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        self
    }
}
