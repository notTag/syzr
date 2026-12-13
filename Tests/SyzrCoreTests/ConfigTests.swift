import Carbon.HIToolbox
import Foundation
import Testing
@testable import SyzrCore

private let hyper = controlKey | optionKey | cmdKey

private func parse(_ json: String) -> Result<Config, ConfigError> {
    Config.parse(Data(json.utf8))
}

private func errorMessage(_ json: String) -> String? {
    guard case .failure(let error) = parse(json) else { return nil }
    return error.message
}

private func combos(_ json: String) -> [HotKeyAction: [KeyCombo]] {
    guard case .success(let config) = parse(json) else { return [:] }
    return Dictionary(grouping: config.bindings, by: \.action).mapValues { $0.map(\.combo) }
}

@Suite struct DefaultConfig {
    @Test func matchesV1Modes() {
        #expect(Config.defaults.modes.percents == [1, 2, 5, 10, 25])
    }

    @Test func matchesV1Registrations() {
        let registrations = Config.defaults.bindings.map { [$0.combo.keyCode, $0.combo.modifiers] }
        #expect(registrations == [
            [kVK_ANSI_0, hyper],
            [kVK_ANSI_Equal, hyper],
            [kVK_ANSI_Minus, hyper],
            [kVK_LeftArrow, hyper],
            [kVK_RightArrow, hyper],
            [kVK_LeftArrow, hyper | shiftKey],
            [kVK_RightArrow, hyper | shiftKey],
            [kVK_UpArrow, hyper],
            [kVK_DownArrow, hyper],
            [kVK_ANSI_F, hyper],
            [kVK_ANSI_H, hyper],
            [kVK_ANSI_C, hyper],
            [kVK_ANSI_RightBracket, hyper],
            [kVK_ANSI_LeftBracket, hyper],
            [kVK_Return, hyper],
        ])
    }

    @Test func freshInstallFileBindsEveryAction() throws {
        let root = try #require(JSONSerialization.jsonObject(with: Data(Config.defaultJSON.utf8)) as? [String: Any])
        let bindingsByName = try #require(root["bindings"] as? [String: [String]])
        let allActionNames = Set(HotKeyAction.allCases.map(\.rawValue))
        let unboundNames = bindingsByName.filter { $0.value.isEmpty }.keys
        #expect(Set(bindingsByName.keys) == allActionNames)
        #expect(unboundNames.isEmpty)
    }

    @Test func extendActionsAreConsecutive() throws {
        let actionNames = HotKeyAction.allCases.map(\.rawValue)
        let extendNames = actionNames.filter { $0.hasPrefix("extend") }
        let firstExtendIndex = try #require(actionNames.firstIndex { $0.hasPrefix("extend") })
        let namesFromFirstExtend = actionNames[firstExtendIndex...]
        #expect(namesFromFirstExtend.starts(with: extendNames))
    }

    @Test func bindsExtendUpToHyperUp() {
        #expect(combos(Config.defaultJSON)[.extendUp] == [KeyCombo(keyCode: kVK_UpArrow, modifiers: hyper)])
    }

    @Test func oldConfigWithoutExtendUpGetsItsDefault() {
        let bound = combos(#"{"bindings": {"fullHeight": ["ctrl+option+cmd+h"]}}"#)
        #expect(bound[.extendUp] == [KeyCombo(keyCode: kVK_UpArrow, modifiers: hyper)])
    }

    @Test func customExtendUpReplacesDefault() {
        let json = #"{"bindings": {"extendUp": ["ctrl+option+shift+up"]}}"#
        let custom = KeyCombo(keyCode: kVK_UpArrow, modifiers: controlKey | optionKey | shiftKey)
        #expect(combos(json)[.extendUp] == [custom])
    }

    @Test func bindsExtendDown() {
        let actions = Config.defaults.bindings.map(\.action)
        #expect(actions.contains(.extendDown))
    }

    @Test func acceptsExtendDownActionName() {
        let bound = combos(#"{"bindings": {"extendDown": ["ctrl+down"]}}"#)
        #expect(bound[.extendDown] == [KeyCombo(keyCode: kVK_DownArrow, modifiers: controlKey)])
    }

    @Test func bindsDisplayMoves() {
        let actions = Config.defaults.bindings.map(\.action)
        #expect(actions.contains(.displayNext))
        #expect(actions.contains(.displayPrevious))
    }

    @Test func emptyObjectUsesDefaults() throws {
        let config = try parse("{}").get()
        #expect(config.modes == Config.defaults.modes)
        #expect(config.bindings == Config.defaults.bindings)
        #expect(config.defaultedActions == Set(HotKeyAction.allCases))
    }

    @Test func missingModesKeepsDefaultModes() throws {
        let config = try parse(#"{"bindings": {}}"#).get()
        #expect(config.modes == Config.defaults.modes)
        #expect(config.bindings == Config.defaults.bindings)
    }

    @Test func extendLeftIsDistinctFromMoveLeft() {
        let kept = Config.defaults.uniqueBindings().kept
        #expect(kept.contains { $0.action == .extendLeft && $0.combo == KeyCombo(keyCode: kVK_LeftArrow, modifiers: hyper | shiftKey) })
        #expect(kept.contains { $0.action == .moveLeft && $0.combo == KeyCombo(keyCode: kVK_LeftArrow, modifiers: hyper) })
    }

    @Test func configWithoutExtendLeftGetsItsDefault() {
        let bound = combos(#"{"bindings": {"moveLeft": ["ctrl+option+cmd+left"]}}"#)
        #expect(bound[.extendLeft] == [KeyCombo(keyCode: kVK_LeftArrow, modifiers: hyper | shiftKey)])
        #expect(bound[.moveLeft]?.count == 1)
    }

    @Test func extendRightIsDistinctFromMoveRight() {
        let kept = Config.defaults.uniqueBindings().kept
        #expect(kept.contains { $0.action == .extendRight && $0.combo == KeyCombo(keyCode: kVK_RightArrow, modifiers: hyper | shiftKey) })
        #expect(kept.contains { $0.action == .moveRight && $0.combo == KeyCombo(keyCode: kVK_RightArrow, modifiers: hyper) })
    }

    @Test func configWithoutExtendRightGetsItsDefault() {
        let bound = combos(#"{"bindings": {"moveRight": ["ctrl+option+cmd+right"]}}"#)
        #expect(bound[.extendRight] == [KeyCombo(keyCode: kVK_RightArrow, modifiers: hyper | shiftKey)])
        #expect(bound[.moveRight]?.count == 1)
    }

    @Test func missingBindingsKeepsDefaultBindings() throws {
        let config = try parse(#"{"modes": [3, 33, 50]}"#).get()
        #expect(config.modes.percents == [3, 33, 50])
        #expect(config.bindings == Config.defaults.bindings)
    }
}

@Suite struct MissingActions {
    static let originalSevenJSON = #"""
    {"bindings": {
      "cycleMode": ["ctrl+option+cmd+0"],
      "grow": ["ctrl+option+cmd+="],
      "shrink": ["ctrl+option+cmd+-"],
      "moveLeft": ["ctrl+option+cmd+left"],
      "moveRight": ["ctrl+option+cmd+right"],
      "fill": ["ctrl+option+cmd+f"],
      "fullHeight": ["ctrl+option+cmd+h"]
    }}
    """#

    @Test func originalSevenConfigBindsEveryAction() throws {
        let config = try parse(Self.originalSevenJSON).get()
        let boundActions = Set(config.bindings.map(\.action))
        #expect(boundActions == Set(HotKeyAction.allCases))
        #expect(config.combos(for: .restore) == Config.defaultCombos(for: .restore))
        #expect(config.defaultedActions.contains(.center))
        #expect(!config.defaultedActions.contains(.grow))
    }

    @Test func emptyArrayStaysUnbound() throws {
        let config = try parse(#"{"bindings": {"center": []}}"#).get()
        #expect(config.combos(for: .center).isEmpty)
        #expect(!config.defaultedActions.contains(.center))
    }

    @Test func explicitCombosAreKeptExactly() throws {
        let config = try parse(#"{"bindings": {"moveLeft": ["ctrl+option+cmd+j"]}}"#).get()
        #expect(config.combos(for: .moveLeft) == [KeyCombo(keyCode: kVK_ANSI_J, modifiers: hyper)])
    }

    @Test func explicitBindingBeatsClashingDefault() throws {
        let config = try parse(#"{"bindings": {"cycleMode": ["ctrl+option+cmd+return"]}}"#).get()
        #expect(config.combos(for: .cycleMode) == [KeyCombo(keyCode: kVK_Return, modifiers: hyper)])
        #expect(config.combos(for: .restore).isEmpty)
        #expect(config.uniqueBindings().duplicates.isEmpty)
    }
}

@Suite struct ModeValidation {
    @Test func duplicatesAreDroppedWithoutError() throws {
        #expect(try parse(#"{"modes": [5, 10, 5]}"#).get().modes.percents == [5, 10])
    }

    @Test(arguments: [#"[]"#, #"[0]"#, #"[101]"#, #"[2.5]"#, #"["5"]"#, #"[true]"#, #""5""#])
    func invalidModesRejectFile(modes: String) {
        #expect(errorMessage(#"{"modes": \#(modes)}"#) != nil)
    }

    @Test func errorNamesThePath() {
        #expect(errorMessage(#"{"modes": [5, 0]}"#) == "modes[1]: must be an integer from 1 to 100")
    }
}

@Suite struct BindingGrammar {
    @Test func aliasesCaseAndWhitespaceAreAccepted() {
        let json = #"{"bindings": {"grow": [" Control + OPT + Command + Up ", "alt+cmd+shift+F12"]}}"#
        #expect(combos(json)[.grow] == [
            KeyCombo(keyCode: kVK_UpArrow, modifiers: hyper),
            KeyCombo(keyCode: kVK_F12, modifiers: optionKey | cmdKey | shiftKey),
        ])
    }

    @Test func enterIsAliasForReturn() {
        let json = #"{"bindings": {"restore": ["cmd+option+shift+enter", "cmd+option+shift+return"]}}"#
        let returnCombo = KeyCombo(keyCode: kVK_Return, modifiers: cmdKey | optionKey | shiftKey)
        #expect(combos(json)[.restore] == [returnCombo, returnCombo])
    }

    @Test func repeatedModifierHasNoExtraEffect() {
        #expect(combos(#"{"bindings": {"fill": ["cmd+cmd+f"]}}"#)[.fill] == [KeyCombo(keyCode: kVK_ANSI_F, modifiers: cmdKey)])
    }

    @Test func emptyActionIsUnboundAndMissingActionIsDefaulted() {
        let bound = combos(#"{"bindings": {"grow": ["cmd+="], "fill": []}}"#)
        #expect(bound[.fill] == nil)
        #expect(bound[.shrink] == Config.defaultCombos(for: .shrink))
        #expect(bound[.grow]?.count == 1)
    }

    @Test(arguments: [
        ("ctrl+option+cmd+plus", #"bindings.grow[0]: unknown key "plus""#),
        ("hyper+f", #"bindings.grow[0]: unknown modifier "hyper""#),
        ("ctrl+option+cmd++", #"bindings.grow[0]: empty token in "ctrl+option+cmd++""#),
        ("shift+f", #"bindings.grow[0]: "shift+f" needs ctrl, option or cmd"#),
        ("f", #"bindings.grow[0]: "f" needs ctrl, option or cmd"#),
    ])
    func unparseableBindingRejectsFile(binding: String, expected: String) {
        #expect(errorMessage(#"{"bindings": {"grow": ["\#(binding)"]}}"#) == expected)
    }

    @Test func bareStringIsRejected() {
        #expect(errorMessage(#"{"bindings": {"grow": "cmd+="}}"#) == "bindings.grow: must be an array of strings")
    }
}

@Suite struct StrictKeys {
    @Test func unknownTopLevelKeyIsRejected() {
        #expect(errorMessage(#"{"mode": [5]}"#) == #"unknown key "mode""#)
    }

    @Test func unknownActionIsRejected() {
        #expect(errorMessage(#"{"bindings": {"Grow": ["cmd+="]}}"#) == #"bindings: unknown action "Grow""#)
    }

    @Test func malformedJSONIsRejected() {
        #expect(errorMessage("{") == "not valid JSON")
        #expect(errorMessage("[]") == "top level must be an object")
    }
}

@Suite struct DuplicateCombos {
    @Test func firstInActionOrderWins() throws {
        let config = try parse(#"{"bindings": {"shrink": ["cmd+="], "grow": ["cmd+="]}}"#).get()
        let duplicates = config.uniqueBindings().duplicates
        #expect(duplicates.map(\.action) == [.shrink])
    }

    @Test func defaultsHaveNoDuplicates() {
        #expect(Config.defaults.uniqueBindings().duplicates.isEmpty)
    }
}

@Suite struct CenterWidthParsing {
    private let rangeError = "centerWidth: must be an integer from 10 to 100"

    @Test func absentKeyUsesDefault() throws {
        #expect(try parse(#"{"modes": [5]}"#).get().centerWidth == 52)
    }

    @Test func defaultJSONIsFiftyTwo() {
        #expect(Config.defaults.centerWidth == 52)
    }

    @Test(arguments: [10, 70, 100])
    func acceptsIntegersInRange(percent: Int) throws {
        #expect(try parse(#"{"centerWidth": \#(percent)}"#).get().centerWidth == percent)
    }

    @Test(arguments: ["9", "101", "52.5", #""52""#, "true"])
    func rejectsInvalidValues(raw: String) {
        #expect(errorMessage(#"{"centerWidth": \#(raw)}"#) == rangeError)
    }
}
