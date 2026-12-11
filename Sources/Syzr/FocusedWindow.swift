import AppKit
import ApplicationServices
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "window")

struct FocusedWindow {
    let element: AXUIElement

    static func current() -> FocusedWindow? {
        guard AXIsProcessTrusted() else {
            log.info("Window action skipped: accessibility not granted")
            return nil
        }
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var focused: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focused)
        guard status == .success, let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            log.info("No focused window: \(status.rawValue)")
            return nil
        }
        return FocusedWindow(element: focused as! AXUIElement)
    }

    var accessibilityFrame: CGRect? {
        guard let origin: CGPoint = value(of: kAXPositionAttribute, as: .cgPoint),
              let size: CGSize = value(of: kAXSizeAttribute, as: .cgSize)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    func setAccessibilityFrame(_ frame: CGRect) {
        var origin = frame.origin
        var size = frame.size
        let position = AXValueCreate(.cgPoint, &origin)!
        let dimensions = AXValueCreate(.cgSize, &size)!
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, position)
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, dimensions)
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, position)
    }

    private func value<T>(of attribute: String, as type: AXValueType) -> T? {
        var raw: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &raw) == .success,
              let raw, CFGetTypeID(raw) == AXValueGetTypeID()
        else { return nil }
        let pointer = UnsafeMutablePointer<T>.allocate(capacity: 1)
        defer { pointer.deallocate() }
        guard AXValueGetValue(raw as! AXValue, type, pointer) else { return nil }
        return pointer.pointee
    }
}

enum WindowMover {
    static func perform(_ action: WindowAction, stepPercent: Int) {
        moveFocusedWindow { frame, screens, screenIndex in
            let screen = screens[screenIndex].visibleFrame
            return Layout.frame(after: action, window: frame, screen: screen, stepPercent: stepPercent)
        }
    }

    static func sendToDisplay(step: Int) {
        moveFocusedWindow { frame, screens, screenIndex in
            guard let targetIndex = Displays.neighbor(of: screenIndex, step: step, among: screens.map(\.frame)) else {
                log.info("Display move skipped: only one display")
                return nil
            }
            let source = screens[screenIndex].visibleFrame
            let target = screens[targetIndex].visibleFrame
            return Displays.transfer(frame, from: source, to: target)
        }
    }

    private static func moveFocusedWindow(to targetFrame: (CGRect, [NSScreen], Int) -> CGRect?) {
        let screens = NSScreen.screens
        guard let window = FocusedWindow.current(),
              let accessibilityFrame = window.accessibilityFrame,
              let primaryHeight = screens.first?.frame.height
        else { return }
        let appKitFrame = Displays.flipped(accessibilityFrame, primaryHeight: primaryHeight)
        guard let screenIndex = indexOfScreen(holding: appKitFrame, among: screens),
              let target = targetFrame(appKitFrame, screens, screenIndex)
        else { return }
        window.setAccessibilityFrame(Displays.flipped(target, primaryHeight: primaryHeight))
    }

    private static func indexOfScreen(holding appKitFrame: CGRect, among screens: [NSScreen]) -> Int? {
        let frames = screens.map(\.frame)
        if let holdingIndex = Displays.indexOfDisplay(holding: appKitFrame, among: frames) {
            return holdingIndex
        }
        guard let mainFrame = NSScreen.main?.frame else { return nil }
        return frames.firstIndex(of: mainFrame)
    }
}
