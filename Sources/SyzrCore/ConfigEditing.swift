import Foundation

extension HotKeyAction {
    public var label: String {
        if self == .fill { return "Fullscreen" }
        let spacedWords = rawValue.reduce(into: "") { text, character in
            text += character.isUppercase ? " " + character.lowercased() : String(character)
        }
        return spacedWords.prefix(1).uppercased() + spacedWords.dropFirst()
    }

    public func explanation(centerWidth: Int) -> String {
        guard let text = Self.explanations[rawValue] else {
            preconditionFailure("ActionExplanations.json has no key \(rawValue)")
        }
        return text.replacingOccurrences(of: "{centerWidth}", with: String(centerWidth))
    }

    static let explanations: [String: String] = {
        guard let url = resourceBundle.url(forResource: "ActionExplanations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: String].self, from: data)
        else { preconditionFailure("ActionExplanations.json is missing or malformed") }
        return table
    }()

    private static let resourceBundle: Bundle = {
        let shippedBundleURL = Bundle.main.resourceURL?.appendingPathComponent("Syzr_SyzrCore.bundle")
        let shippedBundle = shippedBundleURL.flatMap(Bundle.init(url:))
        return shippedBundle ?? .module
    }()
}

extension Binding {
    public init(action: HotKeyAction, combo: KeyCombo) {
        self.init(action: action, combo: combo, source: combo.canonicalText)
    }
}

extension Config {
    private static let notActiveNote = "Not active: duplicate"

    init(
        modes: ModeList,
        bindings: [Binding],
        defaultedActions: Set<HotKeyAction> = [],
        centerWidth: Int = defaultCenterWidth,
        touchpadSwipes: Bool = defaultTouchpadSwipes,
        touchpadFingers: Int = defaultTouchpadFingers,
        touchpadModifiers: Int = defaultTouchpadModifiers
    ) {
        self.modes = modes
        self.bindings = bindings
        self.defaultedActions = defaultedActions
        self.centerWidth = centerWidth
        self.touchpadSwipes = touchpadSwipes
        self.touchpadFingers = touchpadFingers
        self.touchpadModifiers = touchpadModifiers
    }

    public static func defaultCombos(for action: HotKeyAction) -> [KeyCombo] {
        defaults.combos(for: action)
    }

    public func combos(for action: HotKeyAction) -> [KeyCombo] {
        bindings(for: action).map(\.combo)
    }

    public func replacingCombos(_ newCombos: [KeyCombo], for action: HotKeyAction) -> Config {
        let previous = bindings(for: action)
        let replacement = newCombos.map { combo in
            previous.first { $0.combo == combo } ?? Binding(action: action, combo: combo)
        }
        let reordered = HotKeyAction.allCases.flatMap { candidate in
            candidate == action ? replacement : bindings(for: candidate)
        }
        return Config(
            modes: modes,
            bindings: reordered,
            defaultedActions: defaultedActions.subtracting([action]),
            centerWidth: centerWidth,
            touchpadSwipes: touchpadSwipes,
            touchpadFingers: touchpadFingers,
            touchpadModifiers: touchpadModifiers
        )
    }

    public func resettingBindings() -> Config {
        Config(
            modes: modes,
            bindings: Self.defaults.bindings,
            centerWidth: centerWidth,
            touchpadSwipes: touchpadSwipes,
            touchpadFingers: touchpadFingers,
            touchpadModifiers: touchpadModifiers
        )
    }

    public func withCenterWidth(_ percent: Int) -> Config {
        Config(
            modes: modes,
            bindings: bindings,
            defaultedActions: defaultedActions,
            centerWidth: percent,
            touchpadSwipes: touchpadSwipes,
            touchpadFingers: touchpadFingers,
            touchpadModifiers: touchpadModifiers
        )
    }

    public func withTouchpadSwipes(_ isOn: Bool) -> Config {
        Config(
            modes: modes,
            bindings: bindings,
            defaultedActions: defaultedActions,
            centerWidth: centerWidth,
            touchpadSwipes: isOn,
            touchpadFingers: touchpadFingers,
            touchpadModifiers: touchpadModifiers
        )
    }

    public func withTouchpadFingers(_ fingerCount: Int) -> Config {
        Config(
            modes: modes,
            bindings: bindings,
            defaultedActions: defaultedActions,
            centerWidth: centerWidth,
            touchpadSwipes: touchpadSwipes,
            touchpadFingers: fingerCount,
            touchpadModifiers: touchpadModifiers
        )
    }

    public func withTouchpadModifiers(_ modifiers: Int) -> Config {
        Config(
            modes: modes,
            bindings: bindings,
            defaultedActions: defaultedActions,
            centerWidth: centerWidth,
            touchpadSwipes: touchpadSwipes,
            touchpadFingers: touchpadFingers,
            touchpadModifiers: modifiers
        )
    }

    public func duplicateNote(forBindingAt index: Int) -> String? {
        let combo = bindings[index].combo
        let sharingIndices = bindings.indices.filter { bindings[$0].combo == combo }
        guard sharingIndices.count > 1 else { return nil }
        guard sharingIndices.first == index else { return Self.notActiveNote }
        let otherLabels = sharingIndices.dropFirst().map { bindings[$0].action.label }
        return "Also used by " + otherLabels.joined(separator: ", ")
    }

    public func serialized() -> Data {
        let modesLine = "  \"modes\": [" + modes.percents.map(String.init).joined(separator: ", ") + "],"
        let centerWidthLine = "  \"centerWidth\": \(centerWidth),"
        let touchpadSwipesLine = "  \"touchpadSwipes\": \(touchpadSwipes),"
        let touchpadFingersLine = "  \"touchpadFingers\": \(touchpadFingers),"
        let touchpadModifiersText = KeyCombo.canonicalText(forModifiers: touchpadModifiers)
        let touchpadModifiersLine = "  \"touchpadModifiers\": \(Self.jsonString(touchpadModifiersText)),"
        let lines = ["{", modesLine, centerWidthLine, touchpadSwipesLine, touchpadFingersLine, touchpadModifiersLine, bindingsBlock(), "}", ""]
        return Data(lines.joined(separator: "\n").utf8)
    }

    private func bindingsBlock() -> String {
        let explicitActions = HotKeyAction.allCases.filter { !defaultedActions.contains($0) }
        guard !explicitActions.isEmpty else { return "  \"bindings\": {}" }
        let longestName = explicitActions.map(\.rawValue.count).max() ?? 0
        let alignedKeyWidth = longestName + 4
        let actionLines = explicitActions.map { action in
            let key = "\"\(action.rawValue)\":".padding(toLength: alignedKeyWidth, withPad: " ", startingAt: 0)
            let sources = bindings(for: action).map { Self.jsonString($0.source) }
            return "    " + key + "[" + sources.joined(separator: ", ") + "]"
        }
        return "  \"bindings\": {\n" + actionLines.joined(separator: ",\n") + "\n  }"
    }

    private func bindings(for action: HotKeyAction) -> [Binding] {
        bindings.filter { $0.action == action }
    }

    private static func jsonString(_ text: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        let encoded = try! encoder.encode(text)
        return String(decoding: encoded, as: UTF8.self)
    }
}
