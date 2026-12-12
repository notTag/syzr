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

@Suite struct DisplayOrdering {
    let laptop = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let monitor = CGRect(x: 1440, y: 0, width: 2560, height: 1440)
    let leftOfPrimary = CGRect(x: -1920, y: 0, width: 1920, height: 1080)

    @Test func sortsLeftToRight() {
        #expect(Displays.displayOrder([monitor, laptop]) == [1, 0])
    }

    @Test func negativeOriginComesFirst() {
        #expect(Displays.displayOrder([laptop, monitor, leftOfPrimary]) == [2, 0, 1])
    }

    @Test func sameMinXOrdersBottomToTop() {
        let above = CGRect(x: 0, y: 900, width: 1440, height: 900)
        #expect(Displays.displayOrder([above, laptop]) == [1, 0])
    }

    @Test func nextAndPreviousWrap() {
        let frames = [laptop, monitor, leftOfPrimary]
        #expect(Displays.neighbor(of: 2, step: 1, among: frames) == 0)
        #expect(Displays.neighbor(of: 0, step: 1, among: frames) == 1)
        #expect(Displays.neighbor(of: 1, step: 1, among: frames) == 2)
        #expect(Displays.neighbor(of: 2, step: -1, among: frames) == 1)
        #expect(Displays.neighbor(of: 1, step: -1, among: frames) == 0)
    }

    @Test func twoDisplaysBothWaysReachTheOther() {
        #expect(Displays.neighbor(of: 0, step: 1, among: [laptop, monitor]) == 1)
        #expect(Displays.neighbor(of: 0, step: -1, among: [laptop, monitor]) == 1)
    }

    @Test func singleDisplayHasNoNeighbor() {
        #expect(Displays.neighbor(of: 0, step: 1, among: [laptop]) == nil)
    }
}

@Suite struct DisplayTransfer {
    let laptop = CGRect(x: 0, y: 0, width: 1440, height: 875)
    let monitor = CGRect(x: 1440, y: 0, width: 2560, height: 1415)

    @Test func equalSizesOnlyShift() {
        let twin = CGRect(x: 1440, y: 0, width: 1440, height: 875)
        let window = CGRect(x: 100, y: 50, width: 600, height: 400)
        #expect(Displays.transfer(window, from: laptop, to: twin) == CGRect(x: 1540, y: 50, width: 600, height: 400))
    }

    @Test func leftJustifiedHalfStaysLeftHalfBothWays() {
        let leftHalf = CGRect(x: 0, y: 0, width: 720, height: 875)
        let onMonitor = Displays.transfer(leftHalf, from: laptop, to: monitor)
        #expect(onMonitor == CGRect(x: 1440, y: 0, width: 1280, height: 1415))
        #expect(Displays.transfer(onMonitor, from: monitor, to: laptop) == leftHalf)
    }

    @Test func rightJustifiedStaysRightJustified() {
        let window = CGRect(x: 1040, y: 100, width: 400, height: 300)
        let moved = Displays.transfer(window, from: laptop, to: monitor)
        #expect(Layout.isRightJustified(moved, in: monitor))
        #expect(moved.width.rounded() == (400.0 / 1440 * 2560).rounded())
    }

    @Test func largerToSmallerScalesDown() {
        let window = CGRect(x: 1440 + 640, y: 0, width: 1280, height: 1415)
        #expect(Displays.transfer(window, from: monitor, to: laptop) == CGRect(x: 360, y: 0, width: 720, height: 875))
    }

    @Test func filledStaysFilled() {
        #expect(Displays.transfer(laptop, from: laptop, to: monitor) == monitor)
        #expect(Displays.transfer(monitor, from: monitor, to: laptop) == laptop)
    }

    @Test func fullHeightStaysFullHeight() {
        let window = CGRect(x: 200, y: 0, width: 500, height: 875)
        let moved = Displays.transfer(window, from: laptop, to: monitor)
        #expect(moved.minY == monitor.minY)
        #expect(moved.height == monitor.height)
    }

    @Test func widthFloorKeepsMinimumInsideTarget() {
        let narrowTarget = CGRect(x: 1440, y: 0, width: 400, height: 875)
        let window = CGRect(x: 1240, y: 0, width: 200, height: 300)
        let moved = Displays.transfer(window, from: laptop, to: narrowTarget)
        #expect(moved.width == Layout.minWidth)
        #expect(moved.maxX <= narrowTarget.maxX)
    }

    @Test func edgeGapWithinToleranceStaysJustified() {
        let nearLeft = CGRect(x: 2, y: 0, width: 600, height: 400)
        let nearRight = CGRect(x: 838, y: 0, width: 600, height: 400)
        let nearlyFilled = CGRect(x: 2, y: 0, width: 1436, height: 875)
        #expect(Displays.transfer(nearLeft, from: laptop, to: monitor).minX == monitor.minX)
        #expect(Displays.transfer(nearRight, from: laptop, to: monitor).maxX == monitor.maxX)
        #expect(Displays.transfer(nearlyFilled, from: laptop, to: monitor) == monitor)
    }

    @Test func windowBelowMinimumWidthIsNotWidened() {
        let twin = CGRect(x: 1440, y: 0, width: 1440, height: 875)
        let palette = CGRect(x: 100, y: 50, width: 150, height: 300)
        #expect(Displays.transfer(palette, from: laptop, to: twin) == CGRect(x: 1540, y: 50, width: 150, height: 300))
    }

    @Test func windowLargerThanSourceIsNormalizedFirst() {
        let oversized = CGRect(x: -100, y: -50, width: 2000, height: 1000)
        #expect(Displays.transfer(oversized, from: laptop, to: monitor) == monitor)
    }
}
