import AppKit
import ParallelViewCore
import Foundation

let arguments = Set(CommandLine.arguments.dropFirst())

if arguments.contains("--test-mode") {
    exit(LocalTestMode.run())
}

if arguments.contains("--once") {
    let coordinator = WindowCoordinator()
    print(coordinator.runOnce())
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate, StatusMenuControllerDelegate {
    private var menuController: StatusMenuController!
    private var coordinator: WindowCoordinator!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        menuController = StatusMenuController()
        coordinator = WindowCoordinator { [weak self] snapshot in
            self?.menuController.update(snapshot: snapshot)
        }
        menuController.delegate = self
        coordinator.start()
    }

    func togglePaused() {
        coordinator.togglePaused()
    }

    func reflowNow() {
        coordinator.reflowNow()
    }

    func setLayoutMode(_ mode: LayoutMode) {
        coordinator.setLayoutMode(mode)
    }

    func setDisplayTarget(_ target: DisplayTarget) {
        coordinator.setDisplayTarget(target)
    }

    func setAutoReflow(_ enabled: Bool) {
        coordinator.setAutoReflow(enabled)
    }

    func setOpenNewThreadWindows(_ enabled: Bool) {
        coordinator.setOpenNewThreadWindows(enabled)
    }

    func setBlockSidebarHover(_ enabled: Bool) {
        coordinator.setBlockSidebarHover(enabled)
    }

    func handleAccessibility() {
        coordinator.handleAccessibility()
    }

    func quit() {
        NSApp.terminate(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
