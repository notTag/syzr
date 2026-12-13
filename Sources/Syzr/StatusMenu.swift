import AppKit
import ApplicationServices
import os
import ServiceManagement
import SyzrCore

struct ConfigProblem {
    let title: String
    let detail: String
}

final class StatusMenu: NSObject, NSMenuDelegate {
    private static let modeKey = "mode"
    private static let accessibilitySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    private static let liveSupportPage = URL(string: "https://buy.stripe.com/REPLACE_WITH_LIVE_LINK")!
    private static let bundledSupportLink = Bundle.main.object(forInfoDictionaryKey: "SyzrSupportURL") as? String
    private static let supportPage = bundledSupportLink.flatMap { URL(string: $0) } ?? liveSupportPage
    private static let loginItemLog = Logger(subsystem: "com.syzr.app", category: "loginItem")
    private static let runsAsAppBundle = Bundle.main.bundleURL.pathExtension == "app"

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private let reloadConfig: () -> Void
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

    init(modes: ModeList, reloadConfig: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.modes = modes
        self.reloadConfig = reloadConfig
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
        menuItem("Settings…", #selector(showSettings)).keyEquivalent = ","
        menuItem("Open Config…", #selector(openConfig))
        menuItem("Reload Config", #selector(reload))
        if Self.runsAsAppBundle {
            let launchesAtLogin = SMAppService.mainApp.status == .enabled
            menuItem("Launch at Login", #selector(toggleLaunchAtLogin)).state = launchesAtLogin ? .on : .off
        }
        menu.addItem(.separator())
        menuItem("Support SYZR…", #selector(openSupportPage)).toolTip = "SYZR is free. Pay what you want to support it."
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

    @objc private func showSettings() {
        openSettings()
    }

    @objc private func openConfig() {
        ConfigFile.open()
    }

    @objc private func reload() {
        reloadConfig()
    }

    @objc private func toggleLaunchAtLogin() {
        let loginItem = SMAppService.mainApp
        do {
            switch loginItem.status {
            case .enabled: try loginItem.unregister()
            case .requiresApproval: break
            default: try loginItem.register()
            }
        } catch {
            Self.loginItemLog.error("Launch at Login change failed: \(error.localizedDescription, privacy: .public)")
        }
        if loginItem.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}
