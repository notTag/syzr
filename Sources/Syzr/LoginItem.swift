import os
import ServiceManagement

final class LoginItem: ObservableObject {
    private static let log = Logger(subsystem: "com.syzr.app", category: "loginItem")

    private let service = SMAppService.mainApp

    @Published private(set) var isEnabled = false

    static func forRunningAppBundle() -> LoginItem? {
        let runsAsAppBundle = Bundle.main.bundleURL.pathExtension == "app"
        return runsAsAppBundle ? LoginItem() : nil
    }

    private init() {
        refresh()
    }

    func refresh() {
        isEnabled = service.status == .enabled
    }

    func setEnabled(_ shouldEnable: Bool) {
        do {
            switch service.status {
            case .enabled: if !shouldEnable { try service.unregister() }
            case .requiresApproval: break
            default: if shouldEnable { try service.register() }
            }
        } catch {
            Self.log.error("Launch at Login change failed: \(error.localizedDescription, privacy: .public)")
        }
        refresh()
        if service.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}
