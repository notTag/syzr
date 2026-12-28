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
        withoutWindowAnimation {
            writeOrigin(frame.origin)
            writeSize(frame.size)
            return writeOrigin(frame.origin)
        }
    }

    @discardableResult
    func setAccessibilityOrigin(_ origin: CGPoint) -> Bool {
        withoutWindowAnimation { writeOrigin(origin) }
    }

    @discardableResult
    private func writeOrigin(_ origin: CGPoint) -> Bool {
        var origin = origin
        let position = AXValueCreate(.cgPoint, &origin)!
        let status = AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, position)
        return status == .success
    }

    private func writeSize(_ size: CGSize) {
        var size = size
        let dimensions = AXValueCreate(.cgSize, &size)!
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, dimensions)
    }

    private func withoutWindowAnimation<Result>(_ change: () -> Result) -> Result {
        let animatesWindowChanges = "AXEnhancedUserInterface" as CFString
        let app = AXUIElementCreateApplication(processIdentifier)
        var currentValue: CFTypeRef?
        AXUIElementCopyAttributeValue(app, animatesWindowChanges, &currentValue)
        guard currentValue as? Bool == true else { return change() }
        AXUIElementSetAttributeValue(app, animatesWindowChanges, kCFBooleanFalse)
        defer { AXUIElementSetAttributeValue(app, animatesWindowChanges, kCFBooleanTrue) }
        return change()
    }

    private var processIdentifier: pid_t {
        var processIdentifier: pid_t = 0
        AXUIElementGetPid(element, &processIdentifier)
        return processIdentifier
    }

    var isGone: Bool {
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
    private static let displayChangeSettleTime: TimeInterval = 0.1
    private static var originalFrames = OriginalFrames<AXUIElement>()

    static func perform(_ action: WindowAction, stepPercent: Int, centerWidthPercent: Int) {
        guard let placement = WindowPlacement.current() else { return }
        defer { pruneClosedWindows() }
        let screen = placement.visibleFrame
        let target = Layout.frame(
            after: action,
            window: placement.frame,
            screen: screen,
            stepPercent: stepPercent,
            centerWidthPercent: centerWidthPercent
        )
        let accessibilityTarget = saveOriginalAndMove(placement, to: target)
        if action == .center {
            recenterIfWidthRefused(placement.window, target: accessibilityTarget, screen: screen)
        }
        if action == .extendUp {
            restoreBottomIfHeightRefused(placement.window, target: accessibilityTarget)
        }
        if action == .extendLeft {
            restoreRightEdgeIfWidthRefused(placement.window, target: accessibilityTarget)
        }
        if action.isHorizontal {
            placement.slideInside(screen)
        }
    }

    static func sendToDisplay(step: Int) {
        guard let placement = WindowPlacement.current() else { return }
        let screens = placement.screens
        guard let targetIndex = Displays.neighbor(of: placement.screenIndex, step: step, among: screens.map(\.frame)) else {
            log.info("Display move skipped: only one display")
            return
        }
        defer { pruneClosedWindows() }
        let targetScreen = screens[targetIndex].visibleFrame
        let target = Displays.transfer(placement.frame, from: placement.visibleFrame, to: targetScreen)
        let accessibilityTarget = saveOriginalAndMove(placement, to: target)
        DispatchQueue.main.asyncAfter(deadline: .now() + displayChangeSettleTime) {
            finishDisplayMove(of: placement, target: accessibilityTarget, screen: targetScreen)
        }
    }

    private static func finishDisplayMove(of placement: WindowPlacement, target: CGRect, screen: CGRect) {
        guard let settledFrame = placement.window.accessibilityFrame,
              settledFrame.origin == target.origin,
              settledFrame.size != target.size
        else { return }
        placement.window.setAccessibilityFrame(target)
        placement.slideInside(screen)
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
        guard let placement = WindowPlacement.current() else { return }
        defer { pruneClosedWindows() }
        let window = placement.window
        guard let savedFrame = originalFrames.take(for: window.element) else {
            log.info("Restore skipped: no original frame saved for focused window")
            return
        }
        let restored = window.setAccessibilityFrame(placement.reachable(savedFrame))
        if !restored {
            log.info("Restore failed: keeping the original frame for another try")
            originalFrames.saveIfAbsent(savedFrame, for: window.element)
        }
    }

    private static func saveOriginalAndMove(_ placement: WindowPlacement, to target: CGRect) -> CGRect {
        originalFrames.saveIfAbsent(placement.accessibilityFrame, for: placement.window.element)
        return placement.move(to: target)
    }

    private static func pruneClosedWindows() {
        originalFrames.removeAll { FocusedWindow(element: $0).isGone }
    }
}

private struct WindowPlacement {
    let window: FocusedWindow
    let accessibilityFrame: CGRect
    let frame: CGRect
    let screens: [NSScreen]
    let screenIndex: Int
    let primaryHeight: CGFloat

    var visibleFrame: CGRect {
        screens[screenIndex].visibleFrame
    }

    static func current() -> WindowPlacement? {
        let screens = NSScreen.screens
        guard let window = FocusedWindow.current(),
              let accessibilityFrame = window.accessibilityFrame,
              let primaryHeight = screens.first?.frame.height
        else { return nil }
        let frame = Displays.flipped(accessibilityFrame, primaryHeight: primaryHeight)
        guard let screenIndex = indexOfScreen(holding: frame, among: screens) else { return nil }
        return WindowPlacement(
            window: window,
            accessibilityFrame: accessibilityFrame,
            frame: frame,
            screens: screens,
            screenIndex: screenIndex,
            primaryHeight: primaryHeight
        )
    }

    func move(to target: CGRect) -> CGRect {
        let accessibilityTarget = Displays.flipped(target, primaryHeight: primaryHeight)
        window.setAccessibilityFrame(accessibilityTarget)
        return accessibilityTarget
    }

    func reachable(_ savedFrame: CGRect) -> CGRect {
        let savedAppKitFrame = Displays.flipped(savedFrame, primaryHeight: primaryHeight)
        let savedDisplayIndex = Displays.indexOfDisplay(holding: savedAppKitFrame, among: screens.map(\.frame))
        if savedDisplayIndex != nil { return savedFrame }
        let fittedFrame = Displays.fit(savedAppKitFrame, in: visibleFrame)
        return Displays.flipped(fittedFrame, primaryHeight: primaryHeight)
    }

    func slideInside(_ screen: CGRect) {
        guard let accessibilityFrame = window.accessibilityFrame else { return }
        let actualFrame = Displays.flipped(accessibilityFrame, primaryHeight: primaryHeight)
        let fittedFrame = Displays.fit(actualFrame, in: screen)
        let fittedOrigin = Displays.flipped(fittedFrame, primaryHeight: primaryHeight).origin
        guard fittedOrigin != accessibilityFrame.origin else { return }
        window.setAccessibilityOrigin(fittedOrigin)
    }

    private static func indexOfScreen(holding frame: CGRect, among screens: [NSScreen]) -> Int? {
        let frames = screens.map(\.frame)
        if let holdingIndex = Displays.indexOfDisplay(holding: frame, among: frames) {
            return holdingIndex
        }
        guard let mainFrame = NSScreen.main?.frame else { return nil }
        return frames.firstIndex(of: mainFrame)
    }
}
