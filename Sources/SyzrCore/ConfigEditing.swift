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
        switch self {
        case .cycleMode:
            return "Switches to the next mode, then back to the first. The mode is the percentage in the menu bar. It sets how far the Grow, Shrink and Extend shortcuts change a window each time."
        case .grow:
            return "Makes the window wider by the current mode percentage of the screen width. It widens on both sides, but an edge touching the side of the screen stays put."
        case .shrink:
            return "Makes the window narrower by the current mode percentage of the screen width, down to a minimum width. It narrows on both sides, but an edge touching the side of the screen stays put."
        case .moveLeft:
            return "Moves the window left by its own width, stopping at the edge of the screen. If it is already at the left edge, it gets narrower by one mode step instead."
        case .moveRight:
            return "Moves the window right by its own width, stopping at the edge of the screen. If it is already at the right edge, it gets narrower by one mode step instead."
        case .extendLeft:
            return "Moves only the left edge outward, by the current mode percentage of the screen width. The right edge stays put. Stops at the edge of the screen."
        case .extendUp:
            return "Moves only the top edge up, by the current mode percentage of the screen height. The bottom edge stays put. Stops at the top of the usable screen."
        case .extendDown:
            return "Moves only the bottom edge down, by the current mode percentage of the screen height. The top edge stays put. Stops at the bottom of the usable screen."
        case .extendRight:
            return "Moves only the right edge outward, by the current mode percentage of the screen width. The left edge stays put. Stops at the edge of the screen."
        case .fill:
            return "Makes the window cover the whole usable screen. The menu bar and Dock stay visible, and no separate Space is created."
        case .fullHeight:
            return "Makes the window as tall as the usable screen. Its width and left-to-right position stay the same."
        case .center:
            return "Centers the window at \(centerWidth)% of the screen width and full height."
        case .displayNext:
            return "Sends the window to the next display, going left to right and then back to the first. It keeps its relative size and position. Does nothing with one display."
        case .displayPrevious:
            return "Sends the window to the previous display, going right to left and then around to the last. It keeps its relative size and position. Does nothing with one display."
        case .restore:
            return "Puts the window back to the size and position it had before SYZR first changed it. Does nothing if SYZR hasn't changed it since the last restore."
        }
    }
}

extension Binding {
    public init(action: HotKeyAction, combo: KeyCombo) {
        self.init(action: action, combo: combo, source: combo.canonicalText)
    }
}

extension Config {
    private static let notActiveNote = "Not active: duplicate"

    init(modes: ModeList, bindings: [Binding], centerWidth: Int = defaultCenterWidth) {
        self.modes = modes
        self.bindings = bindings
        self.centerWidth = centerWidth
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
        return Config(modes: modes, bindings: reordered, centerWidth: centerWidth)
    }

    public func resettingBindings() -> Config {
        Config(modes: modes, bindings: Self.defaults.bindings, centerWidth: centerWidth)
    }

    public func withCenterWidth(_ percent: Int) -> Config {
        Config(modes: modes, bindings: bindings, centerWidth: percent)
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
        let lines = ["{", modesLine, centerWidthLine, bindingsBlock(), "}", ""]
        return Data(lines.joined(separator: "\n").utf8)
    }

    private func bindingsBlock() -> String {
        let boundActions = HotKeyAction.allCases.filter { !bindings(for: $0).isEmpty }
        guard !boundActions.isEmpty else { return "  \"bindings\": {}" }
        let longestName = boundActions.map(\.rawValue.count).max() ?? 0
        let alignedKeyWidth = longestName + 4
        let actionLines = boundActions.map { action in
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
