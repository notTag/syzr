import AppKit
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "config")

enum ConfigFile {
    static let url: URL = {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport.appendingPathComponent("SYZR/config.json")
    }()

    static func createIfMissing() {
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let directory = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data(Config.defaultJSON.utf8).write(to: url)
        } catch {
            log.error("Could not write default config: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func save(_ config: Config) {
        let target = url.resolvingSymlinksInPath()
        do {
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try config.serialized().write(to: target, options: .atomic)
        } catch {
            log.error("Could not save config: \(error.localizedDescription, privacy: .public)")
        }
    }

    static func load() -> Result<Config, ConfigError> {
        guard let data = FileManager.default.contents(atPath: url.path) else {
            return .failure(ConfigError("could not read \(url.path)"))
        }
        return Config.parse(data)
    }

    static func open() {
        createIfMissing()
        if !NSWorkspace.shared.open(url) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }
}
