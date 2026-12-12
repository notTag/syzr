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

    @discardableResult
    func setAccessibilityFrame(_ frame: CGRect) -> Bool {
        setAccessibilityOrigin(frame.origin)
        var size = frame.size
        let dimensions = AXValueCreate(.cgSize, &size)!
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, dimensions)
        return setAccessibilityOrigin(frame.origin)
    }

    @discardableResult
    func setAccessibilityOrigin(_ origin: CGPoint) -> Bool {
        var origin = origin
        let position = AXValueCreate(.cgPoint, &origin)!
        let status = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, position)
        return status == .success
    }

    var isGone: Bool {
        var processIdentifier: pid_t = 0
        AXUIElementGetPid(element, &processIdentifier)
        guard NSRunningApplication(processIdentifier: processIdentifier) != nil else { return true }
        var role: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        return status == .invalidUIElement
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
    private static var originalFrames = OriginalFrames<AXUIElement>()

    static func perform(_ action: WindowAction, stepPercent: Int) {
        guard let window = FocusedWindow.current(),
              let accessibilityFrame = window.accessibilityFrame,
              let primaryHeight = NSScreen.screens.first?.frame.height
        else { return }
        defer { pruneClosedWindows() }
        originalFrames.saveIfAbsent(accessibilityFrame, for: window.element)
        let appKitFrame = Displays.flipped(accessibilityFrame, primaryHeight: primaryHeight)
        guard let screen = screen(holding: appKitFrame) else { return }
        let target = Layout.frame(after: action, window: appKitFrame, screen: screen.visibleFrame, stepPercent: stepPercent)
        let accessibilityTarget = Displays.flipped(target, primaryHeight: primaryHeight)
        window.setAccessibilityFrame(accessibilityTarget)
        if action == .center {
            recenterIfWidthRefused(window, target: accessibilityTarget, screen: screen.visibleFrame)
        }
        if action == .extendUp {
            restoreBottomIfHeightRefused(window, target: accessibilityTarget)
        }
        if action == .extendLeft {
            restoreRightEdgeIfWidthRefused(window, target: accessibilityTarget)
        }
    }

    private static func restoreBottomIfHeightRefused(_ window: FocusedWindow, target: CGRect) {
        guard let actualHeight = window.accessibilityFrame?.height, actualHeight != target.height else { return }
        let top = target.maxY - actualHeight
        window.setAccessibilityOrigin(CGPoint(x: target.minX, y: top))
    }

    private static func restoreRightEdgeIfWidthRefused(_ window: FocusedWindow, target: CGRect) {
        guard let actualWidth = window.accessibilityFrame?.width, actualWidth != target.width else { return }
        let left = target.maxX - actualWidth
        window.setAccessibilityOrigin(CGPoint(x: left, y: target.minY))
    }

    private static func recenterIfWidthRefused(_ window: FocusedWindow, target: CGRect, screen: CGRect) {
        guard let actualWidth = window.accessibilityFrame?.width, actualWidth != target.width else { return }
        let x = Layout.centeredX(width: actualWidth, in: screen)
        window.setAccessibilityOrigin(CGPoint(x: x, y: target.minY))
    }

    static func restore() {
        guard let window = FocusedWindow.current(),
              let primaryHeight = NSScreen.screens.first?.frame.height
        else { return }
        defer { pruneClosedWindows() }
        guard let savedFrame = originalFrames.take(for: window.element) else {
            log.info("Restore skipped: no original frame saved for focused window")
            return
        }
        let destination = reachableFrame(for: savedFrame, of: window, primaryHeight: primaryHeight)
        let restored = window.setAccessibilityFrame(destination)
        if !restored {
            log.info("Restore failed: keeping the original frame for another try")
            originalFrames.saveIfAbsent(savedFrame, for: window.element)
        }
    }

    private static func reachableFrame(for savedFrame: CGRect, of window: FocusedWindow, primaryHeight: CGFloat) -> CGRect {
        let savedAppKitFrame = Displays.flipped(savedFrame, primaryHeight: primaryHeight)
        let connectedDisplays = NSScreen.screens.map(\.frame)
        let savedDisplayIndex = Displays.indexOfDisplay(holding: savedAppKitFrame, among: connectedDisplays)
        if savedDisplayIndex != nil { return savedFrame }
        let currentFrame = window.accessibilityFrame ?? savedFrame
        let currentAppKitFrame = Displays.flipped(currentFrame, primaryHeight: primaryHeight)
        guard let currentScreen = screen(holding: currentAppKitFrame) else { return savedFrame }
        let clamped = Layout.clamp(savedAppKitFrame, into: currentScreen.visibleFrame)
        return Displays.flipped(clamped, primaryHeight: primaryHeight)
    }

    private static func screen(holding appKitFrame: CGRect) -> NSScreen? {
        let screens = NSScreen.screens
        let screenIndex = Displays.indexOfDisplay(holding: appKitFrame, among: screens.map(\.frame))
        return screenIndex.map { screens[$0] } ?? NSScreen.main
    }

    private static func pruneClosedWindows() {
        originalFrames.removeAll { FocusedWindow(element: $0).isGone }
    }
}
