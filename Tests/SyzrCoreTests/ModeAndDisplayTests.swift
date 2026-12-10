import CoreGraphics
import Testing
@testable import SyzrCore

@Suite struct ModeCycle {
    @Test func cyclesThroughAllModesAndWraps() {
        var mode = Mode.one
        var seen: [Int] = []
        for _ in 0..<6 {
            seen.append(mode.percent)
            mode = mode.next
        }
        #expect(seen == [1, 2, 5, 10, 25, 1])
    }

    @Test func titleShowsPercent() {
        #expect(Mode.five.title == "5%")
    }

    @Test func invalidStoredValueFallsBackToFive() {
        #expect(Mode(stored: 0) == .five)
        #expect(Mode(stored: 7) == .five)
        #expect(Mode(stored: 25) == .twentyFive)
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
