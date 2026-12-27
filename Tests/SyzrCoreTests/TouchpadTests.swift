import Carbon.HIToolbox
import Foundation
import Testing
@testable import SyzrCore

private let hyper = controlKey | optionKey | cmdKey

private func hand(_ count: Int = 3, x: Double = 0, y: Double = 0) -> [TouchingFinger] {
    (0..<count).map { TouchingFinger(id: $0, x: 0.3 + 0.1 * Double($0) + x, y: 0.5 + y) }
}

private func swipes(_ frames: [[TouchingFinger]], fingerCount: Int = 3) -> [SwipeDirection] {
    var recognizer = SwipeRecognizer(fingerCount: fingerCount)
    return frames.compactMap { recognizer.process($0) }
}

@Suite struct SwipeRecognition {
    @Test func leftAndRightFireBeforeLifting() {
        #expect(swipes([hand(), hand(x: 0.05), hand(x: 0.12)]) == [.right])
        #expect(swipes([hand(), hand(x: -0.05), hand(x: -0.12)]) == [.left])
    }

    @Test func holdingAndReversingFireOnce() {
        #expect(swipes([hand(), hand(x: 0.12), hand(x: 0.12), hand(x: 0.25), hand(x: -0.25)]) == [.right])
    }

    @Test func partialLiftDoesNotRearm() {
        #expect(swipes([hand(), hand(x: 0.12), hand(2, x: 0.12), hand(), hand(x: 0.12)]) == [.right])
    }

    @Test func fullLiftAllowsAnotherSwipe() {
        #expect(swipes([hand(), hand(x: 0.12), [], hand(), hand(x: -0.12)]) == [.right, .left])
    }

    @Test(arguments: [2, 4, 5])
    func otherFingerCountsDoNothing(count: Int) {
        #expect(swipes([hand(count), hand(count, x: 0.2)]).isEmpty)
    }

    @Test func fourthFingerCancelsUntilLift() {
        #expect(swipes([hand(), hand(4), hand(), hand(x: 0.2)]).isEmpty)
        #expect(swipes([hand(), hand(4), [], hand(), hand(x: 0.2)]) == [.right])
    }

    @Test func upAndDownFire() {
        #expect(swipes([hand(), hand(y: 0.08), hand(y: 0.16)]) == [.up])
        #expect(swipes([hand(), hand(y: -0.08), hand(y: -0.16)]) == [.down])
    }

    @Test func turningAfterASwipeDoesNotFireAgain() {
        #expect(swipes([hand(), hand(y: 0.16), hand(x: 0.4, y: 0.16)]) == [.up])
    }

    @Test func shortVerticalTravelDoesNotFire() {
        #expect(swipes([hand(), hand(y: 0.14)]).isEmpty)
    }

    @Test func diagonalTravelDoesNotFire() {
        #expect(swipes([hand(), hand(x: 0.12, y: 0.08)]).isEmpty)
        #expect(swipes([hand(), hand(x: 0.09, y: 0.16)]).isEmpty)
    }

    @Test func pinchDoesNotFire() {
        let start = hand()
        let travels = [-0.05, 0.2, 0.2]
        let pinched = zip(start, travels).map { TouchingFinger(id: $0.id, x: $0.x + $1, y: $0.y) }
        #expect(swipes([start, pinched]).isEmpty)
    }

    @Test func shortTravelDoesNotFire() {
        #expect(swipes([hand(), hand(x: 0.09)]).isEmpty)
    }

    @Test func droppingAFingerStartsANewBaseline() {
        #expect(swipes([hand(), hand(x: 0.08), hand(2, x: 0.08), hand(x: 0.08), hand(x: 0.15)]).isEmpty)
        #expect(swipes([hand(), hand(x: 0.08), hand(2, x: 0.08), hand(x: 0.08), hand(x: 0.2)]) == [.right])
    }

    @Test func swappedFingerStartsANewBaseline() {
        let swapped = hand(x: 0.2).map { TouchingFinger(id: $0.id + 1, x: $0.x, y: $0.y) }
        #expect(swipes([hand(), swapped]).isEmpty)
    }
}

@Suite struct GestureMapping {
    @Test func plainSwipesMove() {
        #expect(TouchpadGesture.action(for: .left, modifiers: 0, extendModifiers: hyper) == .moveLeft)
        #expect(TouchpadGesture.action(for: .right, modifiers: 0, extendModifiers: hyper) == .moveRight)
    }

    @Test func verticalSwipesFillAndCenter() {
        #expect(TouchpadGesture.action(for: .up, modifiers: 0, extendModifiers: hyper) == .fill)
        #expect(TouchpadGesture.action(for: .down, modifiers: 0, extendModifiers: hyper) == .center)
        #expect(TouchpadGesture.action(for: .up, modifiers: hyper, extendModifiers: hyper) == nil)
        #expect(TouchpadGesture.action(for: .down, modifiers: hyper, extendModifiers: hyper) == nil)
    }

    @Test func hyperSwipesExtend() {
        #expect(TouchpadGesture.action(for: .left, modifiers: hyper, extendModifiers: hyper) == .extendLeft)
        #expect(TouchpadGesture.action(for: .right, modifiers: hyper, extendModifiers: hyper) == .extendRight)
    }

    @Test(arguments: [cmdKey, shiftKey, controlKey | optionKey, hyper | shiftKey])
    func otherModifiersDoNothing(modifiers: Int) {
        #expect(TouchpadGesture.action(for: .left, modifiers: modifiers, extendModifiers: hyper) == nil)
        #expect(TouchpadGesture.action(for: .right, modifiers: modifiers, extendModifiers: hyper) == nil)
    }

    @Test func textNamesModifiersAndDirection() {
        #expect(TouchpadGesture.all(extendModifiers: hyper).map(\.symbols) == [
            "Swipe ←", "Swipe →", "Swipe ↑", "Swipe ↓", "⌃⌥⌘ Swipe ←", "⌃⌥⌘ Swipe →",
        ])
        #expect(TouchpadGesture.all(extendModifiers: hyper)[0].spokenDescription(fingers: 3) == "Swipe left with three fingers")
        #expect(TouchpadGesture.all(extendModifiers: hyper)[5].spokenDescription(fingers: 3) == "Swipe right with three fingers while holding Control, Option, and Command")
    }
}

@Suite struct TouchpadSwipesConfig {
    private let off = Config.defaults.withTouchpadSwipes(false)

    private func parse(_ json: String) -> Result<Config, ConfigError> {
        Config.parse(Data(json.utf8))
    }

    @Test func missingKeyIsOn() throws {
        #expect(try parse("{}").get().touchpadSwipes)
        #expect(Config.defaults.touchpadSwipes)
    }

    @Test func bothValuesParse() throws {
        #expect(try parse(#"{"touchpadSwipes": true}"#).get().touchpadSwipes)
        #expect(try !parse(#"{"touchpadSwipes": false}"#).get().touchpadSwipes)
    }

    @Test(arguments: ["1", "0", #""true""#, "null"])
    func otherValuesAreRejected(raw: String) {
        #expect(parse(#"{"touchpadSwipes": \#(raw)}"#) == .failure(ConfigError("touchpadSwipes: must be true or false")))
    }

    @Test func everyEditKeepsTheValue() throws {
        #expect(try Config.parse(off.serialized()).get() == off)
        #expect(!off.replacingCombos([], for: .grow).touchpadSwipes)
        #expect(!off.resettingBindings().touchpadSwipes)
        #expect(!off.withCenterWidth(70).touchpadSwipes)
    }

    @Test func togglingChangesNothingElse() {
        #expect(off.withTouchpadSwipes(true) == .defaults)
        #expect(Config.defaults.withCenterWidth(70).withTouchpadSwipes(false).centerWidth == 70)
    }
}

@Suite struct FourFingerSwipes {
    @Test func fourFingersFireEveryDirection() {
        #expect(swipes([hand(4), hand(4, x: -0.12)], fingerCount: 4) == [.left])
        #expect(swipes([hand(4), hand(4, x: 0.12)], fingerCount: 4) == [.right])
        #expect(swipes([hand(4), hand(4, y: 0.16)], fingerCount: 4) == [.up])
        #expect(swipes([hand(4), hand(4, y: -0.16)], fingerCount: 4) == [.down])
    }

    @Test func threeFingersDoNothing() {
        #expect(swipes([hand(3), hand(3, x: 0.2)], fingerCount: 4).isEmpty)
    }

    @Test func fifthFingerCancelsUntilLift() {
        #expect(swipes([hand(4), hand(5), hand(4), hand(4, x: 0.2)], fingerCount: 4).isEmpty)
        #expect(swipes([hand(4), hand(5), [], hand(4), hand(4, x: 0.2)], fingerCount: 4) == [.right])
    }

    @Test func defaultIsThree() {
        #expect(SwipeRecognizer().fingerCount == 3)
    }
}

@Suite struct CustomExtendModifiers {
    private let controlShift = controlKey | shiftKey

    @Test func lookupUsesTheConfiguredModifiers() {
        #expect(TouchpadGesture.action(for: .left, modifiers: controlShift, extendModifiers: controlShift) == .extendLeft)
        #expect(TouchpadGesture.action(for: .right, modifiers: controlShift, extendModifiers: controlShift) == .extendRight)
        #expect(TouchpadGesture.action(for: .left, modifiers: hyper, extendModifiers: controlShift) == nil)
        #expect(TouchpadGesture.action(for: .left, modifiers: 0, extendModifiers: controlShift) == .moveLeft)
    }

    @Test func textNamesTheConfiguredModifiersAndFingerCount() {
        let gestures = TouchpadGesture.all(extendModifiers: controlShift)
        #expect(gestures[4].symbols == "⌃⇧ Swipe ←")
        #expect(gestures[0].spokenDescription(fingers: 4) == "Swipe left with four fingers")
        #expect(gestures[4].spokenDescription(fingers: 4) == "Swipe left with four fingers while holding Control and Shift")
    }
}

@Suite struct TouchpadFingersAndModifiersConfig {
    private func parse(_ json: String) -> Result<Config, ConfigError> {
        Config.parse(Data(json.utf8))
    }

    @Test func missingKeysUseDefaults() throws {
        let config = try parse("{}").get()
        #expect(config.touchpadFingers == 3)
        #expect(config.touchpadModifiers == hyper)
        #expect(Config.defaults.touchpadFingers == 3)
        #expect(Config.defaults.touchpadModifiers == hyper)
    }

    @Test func validValuesParse() throws {
        #expect(try parse(#"{"touchpadFingers": 4}"#).get().touchpadFingers == 4)
        #expect(try parse(#"{"touchpadModifiers": "alt+CTRL"}"#).get().touchpadModifiers == controlKey | optionKey)
        #expect(try parse(#"{"touchpadModifiers": "ctrl+alt+cmd"}"#).get().touchpadModifiers == hyper)
    }

    @Test(arguments: ["5", "2", #""3""#, "3.5", "true", "null"])
    func invalidFingersAreRejected(raw: String) {
        #expect(parse(#"{"touchpadFingers": \#(raw)}"#) == .failure(ConfigError("touchpadFingers: must be 3 or 4")))
    }

    @Test(arguments: [
        (#""""#, "needs at least one modifier"),
        (#""hyper""#, "unknown modifier \"hyper\""),
        (#""ctrl+""#, "empty token in \"ctrl+\""),
        ("42", "must be a string like \"ctrl+option+cmd\""),
    ])
    func invalidModifiersAreRejected(raw: String, message: String) {
        #expect(parse(#"{"touchpadModifiers": \#(raw)}"#) == .failure(ConfigError("touchpadModifiers: \(message)")))
    }

    @Test func roundTripKeepsBothValues() throws {
        let edited = Config.defaults.withTouchpadFingers(4).withTouchpadModifiers(controlKey | shiftKey)
        let text = String(decoding: edited.serialized(), as: UTF8.self)
        #expect(text.contains(#""touchpadFingers": 4,"#))
        #expect(text.contains(#""touchpadModifiers": "ctrl+shift","#))
        #expect(try Config.parse(edited.serialized()).get() == edited)
    }

    @Test func everyEditKeepsBothValues() {
        let edited = Config.defaults.withTouchpadFingers(4).withTouchpadModifiers(cmdKey)
        for config in [edited.resettingBindings(), edited.withCenterWidth(70), edited.withTouchpadSwipes(false), edited.replacingCombos([], for: .grow)] {
            #expect(config.touchpadFingers == 4)
            #expect(config.touchpadModifiers == cmdKey)
        }
    }

    @Test func defaultsSerializeUnchanged() throws {
        #expect(try Config.parse(Config.defaults.serialized()).get() == .defaults)
    }
}
