import AppKit
import ApplicationServices
import ParallelViewCore
import Foundation

struct AXManagedWindow {
    var model: ManagedWindow
    var element: AXUIElement
}

final class AccessibilityWindowService {
    private let appName = "Codex"

    var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    func requestTrustPrompt() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func codexWindows() -> [AXManagedWindow] {
        guard let app = codexApplication() else { return [] }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard let rawWindows: [AXUIElement] = copyAttribute(appElement, kAXWindowsAttribute) else { return [] }

        return rawWindows.enumerated().compactMap { offset, element -> AXManagedWindow? in
            guard let rect = rect(for: element) else { return nil }
            let focused: Bool = copyAttribute(element, kAXFocusedAttribute) ?? false
            return AXManagedWindow(
                model: ManagedWindow(index: offset + 1, rect: rect, focused: focused),
                element: element
            )
        }
    }

    func apply(_ assignments: [(AXManagedWindow, WindowRect)]) {
        for (window, rect) in assignments {
            set(rect: rect, for: window.element)
        }
    }

    func openCodexIfNeeded() {
        guard codexApplication() == nil else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", appName]
        try? process.run()
    }

    func openNewCodexWindow() {
        openCodexIfNeeded()
        guard let app = codexApplication() else { return }
        app.activate(options: [.activateAllWindows])

        if pressNewWindowMenuItem(app: app) {
            return
        }

        let source = CGEventSource(stateID: .hidSystemState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 45, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 45, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }

    private func codexApplication() -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first {
            $0.localizedName == appName || $0.bundleURL?.lastPathComponent == "\(appName).app"
        }
    }

    private func rect(for element: AXUIElement) -> WindowRect? {
        guard
            let positionValue: AXValue = copyAttribute(element, kAXPositionAttribute),
            let sizeValue: AXValue = copyAttribute(element, kAXSizeAttribute)
        else {
            return nil
        }

        var point = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(positionValue, .cgPoint, &point)
        AXValueGetValue(sizeValue, .cgSize, &size)

        return WindowRect(
            x: Int(point.x.rounded()),
            y: Int(point.y.rounded()),
            width: Int(size.width.rounded()),
            height: Int(size.height.rounded())
        )
    }

    private func set(rect: WindowRect, for element: AXUIElement) {
        var point = CGPoint(x: rect.x, y: rect.y)
        var size = CGSize(width: rect.width, height: rect.height)

        if let sizeValue = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue)
        }
        if let positionValue = AXValueCreate(.cgPoint, &point) {
            AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue)
            AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, positionValue)
        }
    }

    private func pressNewWindowMenuItem(app: NSRunningApplication) -> Bool {
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        guard
            let menuBar: AXUIElement = copyAttribute(appElement, kAXMenuBarAttribute),
            let fileItem = firstChild(of: menuBar, title: "File"),
            let menu: AXUIElement = copyAttribute(fileItem, "AXMenu"),
            let newWindow = firstChild(of: menu, title: "New Window")
        else {
            return false
        }

        return AXUIElementPerformAction(newWindow, kAXPressAction as CFString) == .success
    }

    private func firstChild(of element: AXUIElement, title: String) -> AXUIElement? {
        guard let children: [AXUIElement] = copyAttribute(element, kAXChildrenAttribute) else { return nil }
        return children.first { child in
            let childTitle: String? = copyAttribute(child, kAXTitleAttribute)
            return childTitle == title
        }
    }

    private func copyAttribute<T>(_ element: AXUIElement, _ attribute: String) -> T? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success else { return nil }
        return value as? T
    }
}
