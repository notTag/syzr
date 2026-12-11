import CoreGraphics
import Testing
@testable import SyzrCore

@Suite struct ModeListRules {
    let v1Modes = ModeList([1, 2, 5, 10, 25])!

    @Test func cyclesInFileOrderAndWraps() {
        let modes = ModeList([25, 5, 50])!
        #expect(modes.next(after: 25) == 5)
        #expect(modes.next(after: 5) == 50)
        #expect(modes.next(after: 50) == 25)
    }

    @Test func dropsDuplicatesKeepingFirst() {
        #expect(ModeList([5, 10, 5])!.percents == [5, 10])
    }

    @Test func emptyListIsRejected() {
        #expect(ModeList([]) == nil)
    }

    @Test func titleShowsPercent() {
        #expect(ModeList.title(7) == "7%")
    }

    @Test func storedModeInListIsKept() {
        #expect(v1Modes.resolve(stored: 25) == 25)
    }

    @Test func freshInstallPrefersFive() {
        #expect(v1Modes.resolve(stored: 0) == 5)
        #expect(ModeList([3, 33])!.resolve(stored: 0) == 3)
    }

    @Test func storedModeMissingFromListFallsBackToFirst() {
        #expect(ModeList([3, 33, 50])!.resolve(stored: 5) == 3)
        #expect(v1Modes.resolve(stored: 7) == 1)
    }

    @Test func nextAfterUnknownModeIsFirst() {
        #expect(v1Modes.next(after: 7) == 1)
    }
}

@Suite struct DisplayResolution {
    let primary = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let secondary = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

    @Test func flipConvertsBetweenTopLeftAndBottomLeft() {
        let appKit = CGRect(x: 10, y: 100, width: 300, height: 200)
        let accessibility = Displays.flipped(appKit, primaryHeight: 900)
        #expect(accessibility == CGRect(x: 10, y: 600, width: 300, height: 200))
        #expect(Displays.flipped(accessibility, primaryHeight: 900) == appKit)
    }

    @Test func picksDisplayContainingCenter() {
        let window = CGRect(x: 1300, y: 100, width: 400, height: 300)
        #expect(Displays.indexOfDisplay(holding: window, among: [primary, secondary]) == 1)
    }

    @Test func fallsBackToLargestOverlap() {
        let window = CGRect(x: 1000, y: 850, width: 400, height: 300)
        #expect(Displays.indexOfDisplay(holding: window, among: [primary, secondary]) == 0)
    }

    @Test func noOverlapReturnsNil() {
        let window = CGRect(x: 5000, y: 5000, width: 100, height: 100)
        #expect(Displays.indexOfDisplay(holding: window, among: [primary, secondary]) == nil)
    }
}
