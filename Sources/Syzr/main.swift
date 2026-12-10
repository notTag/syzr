import AppKit
import ApplicationServices
import Carbon.HIToolbox
import SyzrCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusMenu: StatusMenu!
    private let hotKeys = HotKeyCenter()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu = StatusMenu()
        promptForAccessibilityIfNeeded()
        limitAccessibilityWaits()
        hotKeys.register(shortcuts())
    }

    private func limitAccessibilityWaits() {
        let maxWaitPerCall: Float = 0.25
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), maxWaitPerCall)
    }

    private func promptForAccessibilityIfNeeded() {
        let promptOption = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([promptOption: true] as CFDictionary)
    }

    private func shortcuts() -> [HotKey] {
        [
            HotKey(kVK_ANSI_0) { [unowned self] in statusMenu.cycleMode() },
            HotKey(kVK_ANSI_Equal) { [unowned self] in run(.grow) },
            HotKey(kVK_ANSI_Equal, plus: shiftKey) { [unowned self] in run(.grow) },
            HotKey(kVK_ANSI_Minus) { [unowned self] in run(.shrink) },
            HotKey(kVK_RightArrow) { [unowned self] in run(.moveRight) },
            HotKey(kVK_LeftArrow) { [unowned self] in run(.moveLeft) },
            HotKey(kVK_ANSI_F) { [unowned self] in run(.fill) },
            HotKey(kVK_ANSI_H) { [unowned self] in run(.fullHeight) },
        ]
    }

    private func run(_ action: WindowAction) {
        WindowMover.perform(action, mode: statusMenu.mode)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
