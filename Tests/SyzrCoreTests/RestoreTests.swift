import CoreGraphics
import Testing
@testable import SyzrCore

private let original = CGRect(x: 10, y: 20, width: 300, height: 200)
private let later = CGRect(x: 500, y: 20, width: 600, height: 200)

@Suite struct OriginalFramesStore {
    @Test func firstSaveWins() {
        var store = OriginalFrames<String>()
        store.saveIfAbsent(original, for: "window")
        store.saveIfAbsent(later, for: "window")
        #expect(store.take(for: "window") == original)
    }

    @Test func takeClearsSoNextSaveIsFresh() {
        var store = OriginalFrames<String>()
        store.saveIfAbsent(original, for: "window")
        _ = store.take(for: "window")
        #expect(store.take(for: "window") == nil)
        store.saveIfAbsent(later, for: "window")
        #expect(store.take(for: "window") == later)
    }

    @Test func unknownWindowHasNothing() {
        var store = OriginalFrames<String>()
        #expect(store.take(for: "never touched") == nil)
    }

    @Test func windowsAreKeptApart() {
        var store = OriginalFrames<String>()
        store.saveIfAbsent(original, for: "first")
        store.saveIfAbsent(later, for: "second")
        #expect(store.take(for: "second") == later)
        #expect(store.take(for: "first") == original)
    }

    @Test func removeAllDropsOnlyMatchingWindows() {
        var store = OriginalFrames<String>()
        store.saveIfAbsent(original, for: "closed")
        store.saveIfAbsent(later, for: "open")
        store.removeAll { $0 == "closed" }
        #expect(store.take(for: "closed") == nil)
        #expect(store.take(for: "open") == later)
    }
}

@Suite struct FitOntoDisplay {
    private let display = CGRect(x: 0, y: 0, width: 1000, height: 800)

    @Test func frameInsideIsUnchanged() {
        let inside = CGRect(x: 100, y: 100, width: 400, height: 300)
        #expect(Displays.fit(inside, in: display) == inside)
    }

    @Test func offScreenFrameShiftsInByTheLeastAmount() {
        let rightOfDisplay = CGRect(x: 1500, y: -200, width: 400, height: 300)
        #expect(Displays.fit(rightOfDisplay, in: display) == CGRect(x: 600, y: 0, width: 400, height: 300))
    }

    @Test func oversizedFrameIsCappedToTheScreen() {
        let oversized = CGRect(x: -100, y: 50, width: 2000, height: 900)
        #expect(Displays.fit(oversized, in: display) == display)
    }

    @Test func offsetScreenIsRespected() {
        let externalDisplay = CGRect(x: -1440, y: 0, width: 1440, height: 900)
        let leftOfIt = CGRect(x: -3000, y: 100, width: 500, height: 400)
        #expect(Displays.fit(leftOfIt, in: externalDisplay) == CGRect(x: -1440, y: 100, width: 500, height: 400))
    }
}
