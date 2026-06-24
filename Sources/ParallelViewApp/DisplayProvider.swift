import AppKit
import ParallelViewCore
import Foundation

struct DisplayProvider {
    func displays() -> [DisplayInfo] {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return [] }

        let top = screens
            .map { $0.frame.origin.y + $0.frame.height }
            .max() ?? 0

        return screens.enumerated().compactMap { index, screen in
            let frame = screen.visibleFrame
            let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
            let rect = WindowRect(
                x: Int(frame.origin.x.rounded()),
                y: Int((top - (frame.origin.y + frame.height)).rounded()),
                width: Int(frame.width.rounded()),
                height: Int(frame.height.rounded())
            )

            return DisplayInfo(
                id: displayID,
                index: index,
                rect: rect,
                isBuiltin: displayID != 0 && CGDisplayIsBuiltin(displayID) != 0
            )
        }
        .sorted { lhs, rhs in
            (lhs.rect.x, lhs.rect.y, lhs.index) < (rhs.rect.x, rhs.rect.y, rhs.index)
        }
    }
}
