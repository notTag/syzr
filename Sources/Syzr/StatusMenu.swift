import AppKit
import ApplicationServices
import SyzrCore

final class StatusMenu: NSObject, NSMenuDelegate {
    private static let modeKey = "mode"
    private static let accessibilitySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    private(set) var mode = Mode(stored: UserDefaults.standard.integer(forKey: StatusMenu.modeKey)) {
        didSet {
            UserDefaults.standard.set(mode.percent, forKey: Self.modeKey)
            refresh()
        }
    }

    override init() {
        super.init()
        menu.delegate = self
        item.menu = menu
        refresh()
    }

    func cycleMode() {
        mode = mode.next
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    private func refresh() {
        item.button?.title = mode.title
        menu.removeAllItems()
        for option in Mode.allCases {
            let entry = NSMenuItem(title: option.title, action: #selector(selectMode(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = option.percent
            entry.state = option == mode ? .on : .off
            menu.addItem(entry)
        }
        if !AXIsProcessTrusted() {
            let grant = NSMenuItem(title: "Grant Accessibility…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
            grant.target = self
            menu.addItem(grant)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit SYZR", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        mode = Mode(stored: sender.tag)
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(Self.accessibilitySettings)
    }
}
