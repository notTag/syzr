import Carbon.HIToolbox

public struct KeyCombo: Hashable, Sendable {
    public let keyCode: Int
    public let modifiers: Int

    public init(keyCode: Int, modifiers: Int) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static func parse(_ text: String) throws -> KeyCombo {
        let tokens = try plusSeparatedTokens(text)
        let typedKeyName = tokens[tokens.count - 1]
        let keyName = keyAliases[typedKeyName] ?? typedKeyName
        guard let keyCode = keyCodes[keyName] else {
            throw ConfigError("unknown key \"\(keyName)\"")
        }
        let modifiers = try parseModifiers(tokens.dropLast())
        let nonShiftModifiers = modifiers & ~shiftKey
        guard nonShiftModifiers != 0 else {
            throw ConfigError("\"\(text)\" needs ctrl, option or cmd")
        }
        return KeyCombo(keyCode: keyCode, modifiers: modifiers)
    }

    static func plusSeparatedTokens(_ text: String) throws -> [String] {
        let tokens = text.split(separator: "+", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        if tokens.contains("") {
            throw ConfigError("empty token in \"\(text)\"")
        }
        return tokens
    }

    static func parseModifiers(_ names: some Sequence<String>) throws -> Int {
        try names.reduce(0) { modifiers, name in
            guard let modifier = modifierMasks[name] else {
                throw ConfigError("unknown modifier \"\(name)\"")
            }
            return modifiers | modifier
        }
    }

    static let modifierMasks: [String: Int] = [
        "ctrl": controlKey, "control": controlKey,
        "option": optionKey, "opt": optionKey, "alt": optionKey,
        "cmd": cmdKey, "command": cmdKey,
        "shift": shiftKey,
    ]

    private static let keyAliases = ["enter": "return"]

    static let keyCodes: [String: Int] = {
        let letters = [
            kVK_ANSI_A, kVK_ANSI_B, kVK_ANSI_C, kVK_ANSI_D, kVK_ANSI_E, kVK_ANSI_F, kVK_ANSI_G,
            kVK_ANSI_H, kVK_ANSI_I, kVK_ANSI_J, kVK_ANSI_K, kVK_ANSI_L, kVK_ANSI_M, kVK_ANSI_N,
            kVK_ANSI_O, kVK_ANSI_P, kVK_ANSI_Q, kVK_ANSI_R, kVK_ANSI_S, kVK_ANSI_T, kVK_ANSI_U,
            kVK_ANSI_V, kVK_ANSI_W, kVK_ANSI_X, kVK_ANSI_Y, kVK_ANSI_Z,
        ]
        let digits = [
            kVK_ANSI_0, kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4,
            kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9,
        ]
        let functionKeys = [
            kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
            kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
        ]
        var table: [String: Int] = [
            "left": kVK_LeftArrow, "right": kVK_RightArrow, "up": kVK_UpArrow, "down": kVK_DownArrow,
            "=": kVK_ANSI_Equal, "-": kVK_ANSI_Minus,
            "[": kVK_ANSI_LeftBracket, "]": kVK_ANSI_RightBracket,
            ";": kVK_ANSI_Semicolon, "'": kVK_ANSI_Quote,
            ",": kVK_ANSI_Comma, ".": kVK_ANSI_Period, "/": kVK_ANSI_Slash,
            "\\": kVK_ANSI_Backslash, "`": kVK_ANSI_Grave,
            "space": kVK_Space, "return": kVK_Return, "tab": kVK_Tab,
            "escape": kVK_Escape, "delete": kVK_Delete,
        ]
        for (letter, code) in zip("abcdefghijklmnopqrstuvwxyz", letters) {
            table[String(letter)] = code
        }
        for (digit, code) in digits.enumerated() {
            table[String(digit)] = code
        }
        for (offset, code) in functionKeys.enumerated() {
            table["f\(offset + 1)"] = code
        }
        return table
    }()
}

extension KeyCombo {
    public static func recorded(keyCode: Int, modifiers: Int) throws -> KeyCombo {
        guard keyNames[keyCode] != nil else {
            throw ConfigError("Key not supported")
        }
        guard modifiers & ~shiftKey != 0 else {
            throw ConfigError("Add ⌃, ⌥ or ⌘")
        }
        return KeyCombo(keyCode: keyCode, modifiers: modifiers)
    }

    public var canonicalText: String {
        let modifierNames = Self.canonicalNames(forModifiers: modifiers)
        return (modifierNames + [keyName]).joined(separator: "+")
    }

    static func canonicalText(forModifiers modifiers: Int) -> String {
        canonicalNames(forModifiers: modifiers).joined(separator: "+")
    }

    private static func canonicalNames(forModifiers modifiers: Int) -> [String] {
        canonicalModifierOrder.filter { modifiers & $0.mask != 0 }.map(\.name)
    }

    public var symbols: String {
        let modifierSymbols = Self.symbols(forModifiers: modifiers)
        let keySymbol = Self.keySymbols[keyName] ?? keyName.uppercased()
        return modifierSymbols + keySymbol
    }

    static func symbols(forModifiers modifiers: Int) -> String {
        symbolModifierOrder.filter { modifiers & $0.mask != 0 }.map(\.symbol).joined()
    }

    static func spokenNames(forModifiers modifiers: Int) -> [String] {
        symbolModifierOrder.filter { modifiers & $0.mask != 0 }.map(\.spokenName)
    }

    private var keyName: String {
        Self.keyNames[keyCode] ?? "key\(keyCode)"
    }

    static let keyNames = Dictionary(uniqueKeysWithValues: keyCodes.map { ($0.value, $0.key) })

    private static let canonicalModifierOrder: [(mask: Int, name: String)] = [
        (controlKey, "ctrl"), (optionKey, "option"), (cmdKey, "cmd"), (shiftKey, "shift"),
    ]

    private static let symbolModifierOrder: [(mask: Int, symbol: String, spokenName: String)] = [
        (controlKey, "⌃", "Control"), (optionKey, "⌥", "Option"), (shiftKey, "⇧", "Shift"), (cmdKey, "⌘", "Command"),
    ]

    private static let keySymbols: [String: String] = [
        "left": "←", "right": "→", "up": "↑", "down": "↓",
        "space": "Space", "return": "↩", "tab": "⇥", "escape": "⎋", "delete": "⌫",
    ]
}
