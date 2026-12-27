import AppKit
import ApplicationServices
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "menu")

struct ConfigProblem {
    let title: String
    let detail: String
}

final class StatusMenu: NSObject, NSMenuDelegate, NSMenuItemValidation {
    private static let modeKey = "mode"
    private static let accessibilitySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    private static let liveSupportPage = URL(string: "https://buy.stripe.com/00w7sL4pReJD4O207mgjC00")!
    private static let bundledSupportLink = Bundle.main.object(forInfoDictionaryKey: "SyzrSupportURL") as? String
    private static let supportPage = bundledSupportLink.flatMap { URL(string: $0) } ?? liveSupportPage
    private static let shareMessage = "I have been using syzr for my mac window management and it's awesome. Try it out: syzr.site"

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let copiedNotice = CopiedNotice()
    private let updater: AppUpdater?
    private let openSettings: () -> Void

    private var modes: ModeList
    private(set) var percent: Int {
        didSet {
            UserDefaults.standard.set(percent, forKey: Self.modeKey)
            refresh()
        }
    }

    var configProblem: ConfigProblem? {
        didSet { refresh() }
    }

    init(modes: ModeList, updater: AppUpdater?, openSettings: @escaping () -> Void) {
        self.modes = modes
        self.updater = updater
        self.openSettings = openSettings
        percent = modes.resolve(stored: UserDefaults.standard.integer(forKey: Self.modeKey))
        super.init()
        menu.delegate = self
        item.menu = menu
        refresh()
    }

    func use(_ newModes: ModeList) {
        modes = newModes
        percent = newModes.resolve(stored: percent)
    }

    func cycleMode() {
        percent = modes.next(after: percent)
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard menuItem.action == #selector(checkForUpdates) else { return true }
        return updater?.canCheckForUpdates ?? false
    }

    private func refresh() {
        item.button?.title = ModeList.title(percent)
        menu.removeAllItems()
        for option in modes.percents {
            let entry = menuItem(ModeList.title(option), #selector(selectMode(_:)))
            entry.tag = option
            entry.state = option == percent ? .on : .off
        }
        if !AXIsProcessTrusted() {
            menuItem("Grant Accessibility…", #selector(openAccessibilitySettings))
        }
        menu.addItem(.separator())
        if let configProblem {
            menuItem(configProblem.title, #selector(openConfig)).toolTip = configProblem.detail
        }
        menuItem("Check for Updates…", #selector(checkForUpdates))
        menuItem("Settings…", #selector(showSettings)).keyEquivalent = ","
        menu.addItem(.separator())
        menuItem("Support SYZR…", #selector(openSupportPage)).toolTip = "SYZR is free. Pay what you want to support it."
        menuItem("Share SYZR", #selector(copyShareMessage)).toolTip = "Copy a note about SYZR to share with a friend"
        menu.addItem(NSMenuItem(title: "Quit SYZR", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @discardableResult
    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        menu.addItem(entry)
        return entry
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        percent = sender.tag
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(Self.accessibilitySettings)
    }

    @objc private func openSupportPage() {
        NSWorkspace.shared.open(Self.supportPage)
    }

    @objc private func copyShareMessage() {
        let clipboard = NSPasteboard.general
        clipboard.clearContents()
        guard clipboard.setString(Self.shareMessage, forType: .string) else {
            log.error("Couldn't copy the share message to the clipboard")
            return
        }
        if let statusButton = item.button {
            copiedNotice.show(below: statusButton)
        }
    }

    @objc private func checkForUpdates() {
        updater?.checkForUpdates()
    }

    @objc private func showSettings() {
        openSettings()
    }

    @objc private func openConfig() {
        ConfigFile.open()
    }
}
