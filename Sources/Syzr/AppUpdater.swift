import AppKit
import Combine
import Sparkle
import os

final class AppUpdater: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
    private static let log = Logger(subsystem: "com.syzr.app", category: "updater")

    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: nil,
        userDriverDelegate: self
    )

    @Published private(set) var canCheckForUpdates = false

    static func forRunningAppBundle() -> AppUpdater? {
        Bundle.main.isAppBundle ? AppUpdater() : nil
    }

    private override init() {
        super.init()
        controller.updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }

    var checksAutomatically: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set {
            objectWillChange.send()
            controller.updater.automaticallyChecksForUpdates = newValue
        }
    }

    func startAndCheckSilently() {
        do {
            try controller.updater.start()
        } catch {
            Self.log.error("Updater did not start: \(error.localizedDescription, privacy: .public)")
            return
        }
        if checksAutomatically {
            controller.updater.checkForUpdatesInBackground()
        }
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        NSApp.unhideWithoutActivation()
    }
}
