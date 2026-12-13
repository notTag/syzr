import Carbon.HIToolbox
import Foundation
import Testing
@testable import SyzrCore

private let hyper = controlKey | optionKey | cmdKey

private func roundTrip(_ config: Config) throws -> Config {
    try Config.parse(config.serialized()).get()
}

@Suite struct Serializer {
    @Test func defaultsRoundTrip() throws {
        #expect(try roundTrip(.defaults) == .defaults)
    }

    @Test func unboundActionsStayUnbound() throws {
        let config = Config.defaults.replacingCombos([], for: .grow).replacingCombos([], for: .fill)
        let restored = try roundTrip(config)
        #expect(restored == config)
        #expect(restored.combos(for: .grow).isEmpty)
    }

    @Test func noBindingsRoundTrip() throws {
        let config = Config(modes: Config.defaults.modes, bindings: [])
        #expect(try roundTrip(config) == config)
    }

    @Test func clearedActionIsWrittenAsEmptyArray() throws {
        let config = Config.defaults.replacingCombos([], for: .center)
        let text = String(decoding: config.serialized(), as: UTF8.self)
        #expect(text.contains(#""center":"#) && text.contains("[]"))
        #expect(try roundTrip(config).combos(for: .center).isEmpty)
    }

    @Test func defaultedActionsStayMissingUntilEdited() throws {
        let config = try Config.parse(Data(#"{"bindings": {"grow": ["cmd+="]}}"#.utf8)).get()
        let text = String(decoding: config.serialized(), as: UTF8.self)
        #expect(!text.contains(#""center""#))
        let edited = config.replacingCombos([], for: .center)
        let editedText = String(decoding: edited.serialized(), as: UTF8.self)
        #expect(editedText.contains(#""center""#))
        #expect(!edited.defaultedActions.contains(.center))
    }

    @Test func defaultedActionsRoundTrip() throws {
        let config = try Config.parse(Data(#"{"bindings": {"grow": ["cmd+="], "fill": []}}"#.utf8)).get()
        let restored = try roundTrip(config)
        #expect(restored == config)
        #expect(restored.defaultedActions == config.defaultedActions)
    }

    @Test func aliasedSourceSurvivesUnrelatedEdit() throws {
        let json = #"{"modes": [3, 50], "bindings": {"fill": ["alt+cmd+f"], "grow": ["cmd+\\"]}}"#
        let config = try Config.parse(Data(json.utf8)).get()
        let edited = config.replacingCombos([KeyCombo(keyCode: kVK_ANSI_S, modifiers: cmdKey)], for: .shrink)
        let restored = try roundTrip(edited)
        #expect(restored == edited)
        #expect(restored.modes.percents == [3, 50])
        let explicitBindings = restored.bindings.filter { !restored.defaultedActions.contains($0.action) }
        let explicitSources = explicitBindings.map(\.source)
        #expect(explicitSources == ["cmd+\\", "cmd+s", "alt+cmd+f"])
    }
}

@Suite struct ComboText {
    static let modifierSets: [Int] = {
        let masks = [controlKey, optionKey, cmdKey, shiftKey]
        return (1..<16).map { bits in
            masks.indices.filter { bits & (1 << $0) != 0 }.reduce(0) { $0 | masks[$1] }
        }.filter { $0 & ~shiftKey != 0 }
    }()

    @Test func canonicalTextRoundTripsEveryKeyAndModifierSet() throws {
        for keyCode in KeyCombo.keyCodes.values {
            for modifiers in Self.modifierSets {
                let combo = KeyCombo(keyCode: keyCode, modifiers: modifiers)
                #expect(try KeyCombo.parse(combo.canonicalText) == combo)
            }
        }
    }

    @Test func canonicalTextMatchesDefaultLayout() {
        #expect(KeyCombo(keyCode: kVK_ANSI_Equal, modifiers: hyper | shiftKey).canonicalText == "ctrl+option+cmd+shift+=")
    }

    @Test(arguments: [
        (kVK_LeftArrow, hyper, "⌃⌥⌘←"),
        (kVK_ANSI_Equal, hyper | shiftKey, "⌃⌥⇧⌘="),
        (kVK_F1, hyper, "⌃⌥⌘F1"),
        (kVK_ANSI_F, cmdKey, "⌘F"),
    ])
    func displaySymbols(keyCode: Int, modifiers: Int, expected: String) {
        #expect(KeyCombo(keyCode: keyCode, modifiers: modifiers).symbols == expected)
    }
}

@Suite struct Recording {
    @Test func acceptsComboWithCommandModifier() throws {
        #expect(try KeyCombo.recorded(keyCode: kVK_ANSI_F, modifiers: cmdKey | shiftKey) == KeyCombo(keyCode: kVK_ANSI_F, modifiers: cmdKey | shiftKey))
    }

    @Test func rejectsShiftOnly() {
        #expect(throws: ConfigError("Add ⌃, ⌥ or ⌘")) { try KeyCombo.recorded(keyCode: kVK_ANSI_F, modifiers: shiftKey) }
    }

    @Test func rejectsUnsupportedKey() {
        #expect(throws: ConfigError("Key not supported")) { try KeyCombo.recorded(keyCode: kVK_ANSI_Keypad1, modifiers: cmdKey) }
    }
}

@Suite struct Editing {
    @Test func defaultCombosPerAction() {
        #expect(Config.defaultCombos(for: .grow) == [
            KeyCombo(keyCode: kVK_ANSI_Equal, modifiers: hyper),
        ])
        #expect(Config(modes: Config.defaults.modes, bindings: []).combos(for: .fill).isEmpty)
    }

    @Test func labelsSplitCamelCase() {
        #expect(HotKeyAction.cycleMode.label == "Cycle mode")
        #expect(HotKeyAction.fullHeight.label == "Full height")
        #expect(HotKeyAction.grow.label == "Grow")
    }

    @Test func fillIsLabeledFullscreenButKeepsItsConfigKey() {
        #expect(HotKeyAction.fill.label == "Fullscreen")
        #expect(HotKeyAction.fill.rawValue == "fill")
    }

    @Test func duplicateNoteNamesFullscreen() {
        let fillCombo = KeyCombo(keyCode: kVK_ANSI_F, modifiers: hyper)
        let config = Config.defaults.replacingCombos([fillCombo], for: .grow)
        let growIndex = config.bindings.firstIndex { $0.action == .grow }!
        #expect(config.duplicateNote(forBindingAt: growIndex) == "Also used by Fullscreen")
    }

    @Test func duplicateNotesMarkWinnerAndLoser() {
        let left = KeyCombo(keyCode: kVK_LeftArrow, modifiers: hyper)
        let config = Config.defaults.replacingCombos([left], for: .moveRight)
        let leftIndex = config.bindings.firstIndex { $0.action == .moveLeft }!
        let rightIndex = config.bindings.firstIndex { $0.action == .moveRight }!
        #expect(config.duplicateNote(forBindingAt: leftIndex) == "Also used by Move right")
        #expect(config.duplicateNote(forBindingAt: rightIndex) == "Not active: duplicate")
        #expect(config.duplicateNote(forBindingAt: 0) == nil)
    }

    @Test func resetKeepsModes() throws {
        let config = try Config.parse(Data(#"{"modes": [7], "bindings": {}}"#.utf8)).get()
        let reset = config.resettingBindings()
        #expect(reset.modes.percents == [7])
        #expect(reset.bindings == Config.defaults.bindings)
    }
}

@Suite struct CenterWidthEditing {
    private let wide = Config.defaults.withCenterWidth(70)

    @Test func roundTripKeepsCenterWidth() throws {
        #expect(try roundTrip(wide).centerWidth == 70)
    }

    @Test func withCenterWidthChangesOnlyCenterWidth() {
        #expect(wide.modes == Config.defaults.modes)
        #expect(wide.bindings == Config.defaults.bindings)
    }

    @Test func bindingEditsKeepCenterWidth() {
        #expect(wide.replacingCombos([], for: .grow).centerWidth == 70)
        #expect(wide.resettingBindings().centerWidth == 70)
    }
}

@Suite struct ActionExplanations {
    @Test func everyActionHasItsOwnExplanation() {
        let explanations = HotKeyAction.allCases.map { $0.explanation(centerWidth: 52) }
        #expect(explanations.allSatisfy { !$0.isEmpty })
        #expect(Set(explanations).count == explanations.count)
    }

    @Test func explanationKeysMatchActions() {
        let actionNames = Set(HotKeyAction.allCases.map(\.rawValue))
        #expect(Set(HotKeyAction.explanations.keys) == actionNames)
    }

    @Test func centerExplanationShowsConfiguredWidth() {
        #expect(HotKeyAction.center.explanation(centerWidth: 70).contains("70%"))
    }
}

@Suite struct InfoTipVisibility {
    @Test func hoverWinsOverFocus() {
        var tip = InfoTipState()
        tip.setFocused(true, for: .grow)
        tip.setHovered(true, for: .shrink)
        #expect(tip.visibleAction == .shrink)
        tip.setHovered(false, for: .shrink)
        #expect(tip.visibleAction == .grow)
        tip.setFocused(false, for: .grow)
        #expect(tip.visibleAction == nil)
    }

    @Test func lateExitFromPreviousIconKeepsTheNewOne() {
        var tip = InfoTipState()
        tip.setHovered(true, for: .grow)
        tip.setHovered(true, for: .shrink)
        tip.setHovered(false, for: .grow)
        #expect(tip.visibleAction == .shrink)
    }

    @Test func dismissedTipStaysClosedUntilReentered() {
        var tip = InfoTipState()
        tip.setFocused(true, for: .grow)
        tip.setHovered(true, for: .grow)
        tip.dismiss()
        #expect(tip.visibleAction == nil)
        tip.setHovered(false, for: .grow)
        #expect(tip.visibleAction == nil)
        tip.setHovered(true, for: .grow)
        #expect(tip.visibleAction == .grow)
    }
}
