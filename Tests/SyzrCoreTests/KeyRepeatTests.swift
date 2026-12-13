import Testing
@testable import SyzrCore

@Suite struct RepeatIntervalClamping {
    @Test func defaultIsPointTwo() {
        #expect(RepeatInterval.defaultSeconds == 0.2)
    }

    @Test func outOfRangeClamps() {
        #expect(RepeatInterval.clamped(0) == 0.05)
        #expect(RepeatInterval.clamped(-3) == 0.05)
        #expect(RepeatInterval.clamped(9) == 2.0)
    }

    @Test func snapsToStep() {
        #expect(RepeatInterval.clamped(0.33) == 0.35)
        #expect(RepeatInterval.clamped(0.15) == 0.15)
        #expect(RepeatInterval.clamped(1.0) == 1.0)
    }

    @Test func nonFiniteFallsBackToDefault() {
        #expect(RepeatInterval.clamped(.nan) == 0.2)
        #expect(RepeatInterval.clamped(.infinity) == 0.2)
    }
}

@Suite struct HeldKeyTracking {
    @Test func firstPressFires() {
        var keys = HeldKeys<Int>()
        let fired = keys.press(1)
        #expect(fired)
    }

    @Test func repeatedPressWhileHeldIsSwallowed() {
        var keys = HeldKeys<Int>()
        _ = keys.press(1)
        let firedAgain = keys.press(1)
        #expect(!firedAgain)
    }

    @Test func releaseResetsSoNextPressFires() {
        var keys = HeldKeys<Int>()
        _ = keys.press(1)
        keys.release(1)
        let firedAfterRelease = keys.press(1)
        #expect(firedAfterRelease)
    }

    @Test func keysAreIndependent() {
        var keys = HeldKeys<Int>()
        _ = keys.press(1)
        let otherKeyFired = keys.press(2)
        #expect(otherKeyFired)
    }

    @Test func releaseAllResetsEveryKey() {
        var keys = HeldKeys<Int>()
        _ = keys.press(1)
        _ = keys.press(2)
        keys.releaseAll()
        let firstFired = keys.press(1)
        let secondFired = keys.press(2)
        #expect(firstFired && secondFired)
    }
}

@Suite struct RepeatableActions {
    @Test func stepActionsRepeat() {
        let stepActions: [HotKeyAction] = [.grow, .shrink, .moveLeft, .moveRight, .extendLeft, .extendRight, .extendUp, .extendDown]
        let allRepeat = stepActions.allSatisfy(\.repeatsWhileHeld)
        #expect(allRepeat)
    }

    @Test func oneShotActionsDoNotRepeat() {
        let oneShotActions: [HotKeyAction] = [.cycleMode, .fill, .fullHeight, .center, .displayNext, .displayPrevious, .restore]
        let anyRepeats = oneShotActions.contains(where: \.repeatsWhileHeld)
        #expect(!anyRepeats)
    }
}
