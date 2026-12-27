import AppKit
import ApplicationServices
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "config")

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusMenu: StatusMenu!
    private let hotKeys = HotKeyCenter()
    private let trackpadSwipes = TrackpadSwipeMonitor()
    private var isRecordingShortcut = false
    private var lastGoodConfig: Config?
    private let updater = AppUpdater.forRunningAppBundle()
    private lazy var settings = SettingsModel(updater: updater)
    private lazy var settingsWindow = SettingsWindow(model: settings)

    private var activeConfig: Config {
        lastGoodConfig ?? .defaults
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        ConfigFile.createIfMissing()
        let launchProblem = loadConfig()
        statusMenu = StatusMenu(
            modes: activeConfig.modes,
            updater: updater,
            openSettings: { [unowned self] in settingsWindow.show() }
        )
        statusMenu.configProblem = launchProblem
        connectSettings()
        promptForAccessibilityIfNeeded()
        limitAccessibilityWaits()
        registerHotKeys()
        connectTrackpadSwipes()
        updater?.startAndCheckSilently()
    }

    private func connectTrackpadSwipes() {
        trackpadSwipes.onSwipe = { [unowned self] direction in perform(direction) }
        applyTouchpadConfig()
    }

    private func applyTouchpadConfig() {
        trackpadSwipes.fingerCount = activeConfig.touchpadFingers
        trackpadSwipes.isEnabled = activeConfig.touchpadSwipes
    }

    private func perform(_ direction: SwipeDirection) {
        guard !isRecordingShortcut, !threeFingerDragBlocksSwipes else { return }
        let heldModifiers = NSEvent.modifierFlags.carbonModifiers
        guard let action = TouchpadGesture.action(
            for: direction,
            modifiers: heldModifiers,
            extendModifiers: activeConfig.touchpadModifiers
        ) else { return }
        let runAction = handler(for: action)
        runAction()
    }

    private var threeFingerDragBlocksSwipes: Bool {
        activeConfig.touchpadFingers == 3 && threeFingerDragIsOn
    }

    private var threeFingerDragIsOn: Bool {
        let trackpadDomains = ["com.apple.AppleMultitouchTrackpad", "com.apple.driver.AppleBluetoothMultitouch.trackpad"]
        return trackpadDomains.contains { domain in
            CFPreferencesCopyAppValue("TrackpadThreeFingerDrag" as CFString, domain as CFString) as? Bool == true
        }
    }

    private func connectSettings() {
        settings.swipesAreAvailable = trackpadSwipes.isAvailable
        settings.save = { [unowned self] config in
            try ConfigFile.save(config)
            reloadConfig()
        }
        settings.reload = { [unowned self] in reloadConfig() }
        settings.setHotKeysSuspended = { [unowned self] suspended in
            isRecordingShortcut = suspended
            if suspended {
                hotKeys.replaceAll(with: [])
            } else {
                registerHotKeys()
            }
        }
        showActiveConfigInSettings()
    }

    private func showActiveConfigInSettings() {
        settings.config = activeConfig
        settings.problem = statusMenu.configProblem
    }

    private func limitAccessibilityWaits() {
        let maxWaitPerCall: Float = 0.25
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), maxWaitPerCall)
    }

    private func promptForAccessibilityIfNeeded() {
        let promptOption = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([promptOption: true] as CFDictionary)
    }

    private func reloadConfig() {
        settings.stopRecording()
        statusMenu.configProblem = loadConfig()
        statusMenu.use(activeConfig.modes)
        registerHotKeys()
        applyTouchpadConfig()
        showActiveConfigInSettings()
    }

    private func loadConfig() -> ConfigProblem? {
        switch ConfigFile.load() {
        case .success(let config):
            lastGoodConfig = config
            return nil
        case .failure(let error):
            log.error("Config rejected: \(error.message, privacy: .public)")
            let fallback = lastGoodConfig == nil ? "defaults" : "last good config"
            return ConfigProblem(title: "Config error — using \(fallback)", detail: error.message)
        }
    }

    private func registerHotKeys() {
        let (kept, duplicates) = activeConfig.uniqueBindings()
        for duplicate in duplicates {
            log.error("Skipped \(duplicate.action.rawValue, privacy: .public) \"\(duplicate.source, privacy: .public)\": combo already bound")
        }
        let shortcuts = kept.map { binding in
            HotKey(
                combo: binding.combo,
                name: binding.source,
                repeatsWhileHeld: binding.action.repeatsWhileHeld,
                action: handler(for: binding.action)
            )
        }
        settings.unregisteredCombos = hotKeys.replaceAll(with: shortcuts)
    }

    private func handler(for action: HotKeyAction) -> () -> Void {
        switch action {
        case .cycleMode: return { [unowned self] in statusMenu.cycleMode() }
        case .grow: return { [unowned self] in run(.grow) }
        case .shrink: return { [unowned self] in run(.shrink) }
        case .moveLeft: return { [unowned self] in run(.moveLeft) }
        case .moveRight: return { [unowned self] in run(.moveRight) }
        case .extendLeft: return { [unowned self] in run(.extendLeft) }
        case .extendRight: return { [unowned self] in run(.extendRight) }
        case .fill: return { [unowned self] in run(.fill) }
        case .fullHeight: return { [unowned self] in run(.fullHeight) }
        case .center: return { [unowned self] in run(.center) }
        case .extendUp: return { [unowned self] in run(.extendUp) }
        case .extendDown: return { [unowned self] in run(.extendDown) }
        case .displayNext: return { WindowMover.sendToDisplay(step: 1) }
        case .displayPrevious: return { WindowMover.sendToDisplay(step: -1) }
        case .restore: return { WindowMover.restore() }
        }
    }

    private func run(_ action: WindowAction) {
        WindowMover.perform(action, stepPercent: statusMenu.percent, centerWidthPercent: activeConfig.centerWidth)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
