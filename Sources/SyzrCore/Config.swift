import Foundation

public enum HotKeyAction: String, CaseIterable, Sendable {
    case cycleMode, grow, shrink, moveLeft, moveRight, extendLeft, extendRight, extendUp, extendDown, fill, fullHeight, center, displayNext, displayPrevious, restore
}

public struct ConfigError: Error, Equatable, Sendable {
    public let message: String

    public init(_ message: String) {
        self.message = message
    }

    func at(_ path: String) -> ConfigError {
        ConfigError("\(path): \(message)")
    }
}

public struct Binding: Equatable, Sendable {
    public let action: HotKeyAction
    public let combo: KeyCombo
    public let source: String
}

public struct Config: Equatable, Sendable {
    public let modes: ModeList
    public let bindings: [Binding]
    public let centerWidth: Int

    public static let centerWidthRange = 10...100
    public static let defaultCenterWidth = 52

    public static let defaultJSON = """
    {
      "modes": [1, 2, 5, 10, 25],
      "centerWidth": 52,
      "bindings": {
        "cycleMode":       ["ctrl+option+cmd+0"],
        "grow":            ["ctrl+option+cmd+=", "ctrl+option+cmd+shift+="],
        "shrink":          ["ctrl+option+cmd+-"],
        "moveLeft":        ["ctrl+option+cmd+left"],
        "moveRight":       ["ctrl+option+cmd+right"],
        "extendLeft":      ["ctrl+option+cmd+shift+left"],
        "extendRight":     ["ctrl+option+cmd+shift+right"],
        "extendUp":        ["ctrl+option+cmd+up"],
        "extendDown":      ["ctrl+option+cmd+down"],
        "fill":            ["ctrl+option+cmd+f"],
        "fullHeight":      ["ctrl+option+cmd+h"],
        "center":          ["ctrl+option+cmd+c"],
        "displayNext":     ["ctrl+option+cmd+]"],
        "displayPrevious": ["ctrl+option+cmd+["],
        "restore":         ["ctrl+option+cmd+return"]
      }
    }

    """

    public static let defaults: Config = {
        let defaultData = Data(defaultJSON.utf8)
        return try! parse(defaultData).get()
    }()

    public static func parse(_ data: Data) -> Result<Config, ConfigError> {
        Result {
            let root = try jsonObject(from: data)
            return try Config(root: root)
        }.mapError { $0 as! ConfigError }
    }

    public func uniqueBindings() -> (kept: [Binding], duplicates: [Binding]) {
        var claimedCombos = Set<KeyCombo>()
        var kept: [Binding] = []
        var duplicates: [Binding] = []
        for binding in bindings {
            if claimedCombos.insert(binding.combo).inserted {
                kept.append(binding)
            } else {
                duplicates.append(binding)
            }
        }
        return (kept, duplicates)
    }

    private static let topLevelKeys: Set<String> = ["modes", "centerWidth", "bindings"]

    private static func jsonObject(from data: Data) throws -> [String: Any] {
        let parsed: Any
        do {
            parsed = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw ConfigError("not valid JSON")
        }
        guard let root = parsed as? [String: Any] else {
            throw ConfigError("top level must be an object")
        }
        return root
    }

    private init(root: [String: Any]) throws {
        let unknownKeys = Set(root.keys).subtracting(Self.topLevelKeys)
        if let unknownKey = unknownKeys.sorted().first {
            throw ConfigError("unknown key \"\(unknownKey)\"")
        }
        modes = try root["modes"].map(Self.parseModes) ?? Self.defaults.modes
        bindings = try root["bindings"].map(Self.parseBindings) ?? Self.defaults.bindings
        centerWidth = try root["centerWidth"].map(Self.parseCenterWidth) ?? Self.defaultCenterWidth
    }

    private static func parseCenterWidth(_ value: Any) throws -> Int {
        guard let percent = exactInteger(value), centerWidthRange.contains(percent) else {
            throw ConfigError("must be an integer from \(centerWidthRange.lowerBound) to \(centerWidthRange.upperBound)").at("centerWidth")
        }
        return percent
    }

    private static func parseModes(_ value: Any) throws -> ModeList {
        guard let rawModes = value as? [Any] else {
            throw ConfigError("must be an array of integers").at("modes")
        }
        let percents = try rawModes.enumerated().map { index, rawMode in
            guard let percent = exactInteger(rawMode), ModeList.validPercents.contains(percent) else {
                throw ConfigError("must be an integer from 1 to 100").at("modes[\(index)]")
            }
            return percent
        }
        guard let modes = ModeList(percents) else {
            throw ConfigError("needs at least one mode").at("modes")
        }
        return modes
    }

    private static func parseBindings(_ value: Any) throws -> [Binding] {
        guard let bindingsByName = value as? [String: Any] else {
            throw ConfigError("must be an object").at("bindings")
        }
        let knownNames = Set(HotKeyAction.allCases.map(\.rawValue))
        if let unknownName = Set(bindingsByName.keys).subtracting(knownNames).sorted().first {
            throw ConfigError("unknown action \"\(unknownName)\"").at("bindings")
        }
        var bindings: [Binding] = []
        for action in HotKeyAction.allCases {
            guard let rawCombos = bindingsByName[action.rawValue] else { continue }
            let path = "bindings.\(action.rawValue)"
            guard let sources = rawCombos as? [String] else {
                throw ConfigError("must be an array of strings").at(path)
            }
            for (index, source) in sources.enumerated() {
                do {
                    let combo = try KeyCombo.parse(source)
                    bindings.append(Binding(action: action, combo: combo, source: source))
                } catch let error as ConfigError {
                    throw error.at("\(path)[\(index)]")
                }
            }
        }
        return bindings
    }

    private static func exactInteger(_ value: Any) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let integer = number.intValue
        return Double(integer) == number.doubleValue ? integer : nil
    }
}
