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

    func setAccessibilityFrame(_ frame: CGRect, keepingBottomEdge: Bool) {
        setPosition(frame.origin)
        setSize(frame.size)
        let acceptedHeight = accessibilityFrame?.height ?? frame.height
        let top = keepingBottomEdge ? frame.maxY - acceptedHeight : frame.minY
        setPosition(CGPoint(x: frame.minX, y: top))
    }

    private func setPosition(_ position: CGPoint) {
        var origin = position
        let value = AXValueCreate(.cgPoint, &origin)!
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
    }

    private func setSize(_ size: CGSize) {
        var dimensions = size
        let value = AXValueCreate(.cgSize, &dimensions)!
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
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
        guard let window = FocusedWindow.current(),
              let accessibilityFrame = window.accessibilityFrame,
              let primaryHeight = NSScreen.screens.first?.frame.height
        else { return }
        let appKitFrame = Displays.flipped(accessibilityFrame, primaryHeight: primaryHeight)
        let screens = NSScreen.screens
        let screenIndex = Displays.indexOfDisplay(holding: appKitFrame, among: screens.map(\.frame))
        guard let screen = screenIndex.map({ screens[$0] }) ?? NSScreen.main else { return }
        let target = Layout.frame(after: action, window: appKitFrame, screen: screen.visibleFrame, stepPercent: stepPercent)
        let accessibilityTarget = Displays.flipped(target, primaryHeight: primaryHeight)
        window.setAccessibilityFrame(accessibilityTarget, keepingBottomEdge: action == .extendUp)
    }
}
