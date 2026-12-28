import CoreGraphics
import Testing
@testable import SyzrCore

let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
let windowY: CGFloat = 100
let windowHeight: CGFloat = 400

func window(x: CGFloat, width: CGFloat) -> CGRect {
    CGRect(x: x, y: windowY, width: width, height: windowHeight)
}

func horizontal(
    _ action: WindowAction,
    x: CGFloat,
    width: CGFloat,
    stepPercent: Int = 10,
    on display: CGRect = screen
) -> [CGFloat] {
    let start = CGRect(x: x, y: display.minY + windowY, width: width, height: windowHeight)
    let result = Layout.frame(after: action, window: start, screen: display, stepPercent: stepPercent, centerWidthPercent: 52)
    return [result.minX, result.width]
}

@Suite struct Grow {
    @Test func freeWindowGrowsEquallyOnBothSides() {
        #expect(horizontal(.grow, x: 300, width: 200) == [250, 300])
    }

    @Test func leftJustifiedGrowsRightOnly() {
        #expect(horizontal(.grow, x: 0, width: 300) == [0, 400])
    }

    @Test func rightJustifiedGrowsLeftOnly() {
        #expect(horizontal(.grow, x: 700, width: 300) == [600, 400])
    }

    @Test func fullWidthStaysFullWidth() {
        #expect(horizontal(.grow, x: 0, width: 1000) == [0, 1000])
    }

    @Test func clampsToScreenWidth() {
        #expect(horizontal(.grow, x: 0, width: 950) == [0, 1000])
    }

    @Test func freeWindowHittingEdgePinsAndGrowsOtherSide() {
        #expect(horizontal(.grow, x: 20, width: 200, stepPercent: 25) == [0, 450])
    }

    @Test func rightEdgeWithinToleranceCountsAsJustified() {
        #expect(horizontal(.grow, x: 698, width: 300) == [600, 400])
    }

    @Test func keepsVerticalFrame() {
        let result = Layout.frame(after: .grow, window: window(x: 300, width: 200), screen: screen, stepPercent: 10, centerWidthPercent: 52)
        #expect(result.minY == windowY)
        #expect(result.height == windowHeight)
    }
}

@Suite struct Shrink {
    @Test func freeWindowShrinksEquallyFromBothSides() {
        #expect(horizontal(.shrink, x: 300, width: 400) == [350, 300])
    }

    @Test func leftJustifiedShrinksFromRight() {
        #expect(horizontal(.shrink, x: 0, width: 400) == [0, 300])
    }

    @Test func rightJustifiedShrinksFromLeft() {
        #expect(horizontal(.shrink, x: 600, width: 400) == [700, 300])
    }

    @Test func fullWidthCountsAsLeftJustified() {
        #expect(horizontal(.shrink, x: 0, width: 1000) == [0, 900])
    }

    @Test func clampsAtMinimumWidth() {
        #expect(horizontal(.shrink, x: 300, width: 250) == [325, 200])
    }

    @Test func atMinimumWidthIsNoOp() {
        #expect(horizontal(.shrink, x: 300, width: 200) == [300, 200])
    }

    @Test func belowMinimumWidthIsNoOp() {
        #expect(horizontal(.shrink, x: 300, width: 150) == [300, 150])
    }

    @Test func leftEdgeWithinToleranceCountsAsJustified() {
        #expect(horizontal(.shrink, x: 2, width: 500) == [0, 400])
    }

    @Test func leftEdgeBeyondToleranceIsFree() {
        #expect(horizontal(.shrink, x: 3, width: 500) == [53, 400])
    }
}

@Suite struct MoveRight {
    @Test func movesByOwnWidth() {
        #expect(horizontal(.moveRight, x: 100, width: 200) == [300, 200])
    }

    @Test func overflowRightJustifies() {
        #expect(horizontal(.moveRight, x: 600, width: 300) == [700, 300])
    }

    @Test func exactFitLandsOnEdge() {
        #expect(horizontal(.moveRight, x: 400, width: 300) == [700, 300])
    }

    @Test func rightJustifiedShrinksFromLeft() {
        #expect(horizontal(.moveRight, x: 700, width: 300) == [800, 200])
    }

    @Test func rightJustifiedAtMinimumWidthIsNoOp() {
        #expect(horizontal(.moveRight, x: 800, width: 200) == [800, 200])
    }

    @Test func repeatedMovesNeverPassTheRightEdge() {
        var frame = window(x: 300, width: 520)
        for _ in 1...10 {
            frame = Layout.frame(after: .moveRight, window: frame, screen: screen, stepPercent: 2, centerWidthPercent: 52)
            #expect(frame.maxX == screen.maxX)
        }
    }

    @Test func fullWidthShrinksFromLeft() {
        #expect(horizontal(.moveRight, x: 0, width: 1000) == [100, 900])
    }
}

@Suite struct MoveLeft {
    @Test func movesByOwnWidth() {
        #expect(horizontal(.moveLeft, x: 500, width: 200) == [300, 200])
    }

    @Test func overflowLeftJustifies() {
        #expect(horizontal(.moveLeft, x: 100, width: 300) == [0, 300])
    }

    @Test func leftJustifiedShrinksFromRight() {
        #expect(horizontal(.moveLeft, x: 0, width: 300) == [0, 200])
    }

    @Test func leftJustifiedAtMinimumWidthIsNoOp() {
        #expect(horizontal(.moveLeft, x: 0, width: 200) == [0, 200])
    }
}

@Suite struct ExtendLeft {
    let leftSecondary = CGRect(x: -1000, y: 0, width: 1000, height: 800)

    @Test func rightSideWindowExtendsLeftKeepingRightEdge() {
        #expect(horizontal(.extendLeft, x: 500, width: 300) == [400, 400])
    }

    @Test func rightJustifiedExtendsLeft() {
        #expect(horizontal(.extendLeft, x: 700, width: 300) == [600, 400])
    }

    @Test func clampsAtScreenLeftEdge() {
        #expect(horizontal(.extendLeft, x: 50, width: 300) == [0, 350])
    }

    @Test func atScreenLeftEdgeIsNoOp() {
        #expect(horizontal(.extendLeft, x: 0, width: 500) == [0, 500])
    }

    @Test func widerThanScreenFitsToScreen() {
        #expect(horizontal(.extendLeft, x: -100, width: 1200) == [0, 1000])
    }

    @Test func hangingOffRightEdgeIsPulledInThenExtended() {
        #expect(horizontal(.extendLeft, x: 800, width: 300) == [600, 400])
    }

    @Test func extendsOnNegativeOriginScreen() {
        #expect(horizontal(.extendLeft, x: -500, width: 300, on: leftSecondary) == [-600, 400])
    }

    @Test func clampsAtNegativeOriginScreenEdge() {
        #expect(horizontal(.extendLeft, x: -950, width: 300, on: leftSecondary) == [-1000, 350])
    }

    @Test func keepsVerticalFrame() {
        let result = Layout.frame(after: .extendLeft, window: window(x: 500, width: 300), screen: screen, stepPercent: 10, centerWidthPercent: 52)
        #expect(result.minY == windowY)
        #expect(result.height == windowHeight)
    }
}

@Suite struct ExtendRight {
    let leftSecondary = CGRect(x: -1000, y: 0, width: 1000, height: 800)

    @Test func leftSideWindowExtendsRightKeepingLeftEdge() {
        #expect(horizontal(.extendRight, x: 200, width: 300) == [200, 400])
    }

    @Test func leftJustifiedExtendsRight() {
        #expect(horizontal(.extendRight, x: 0, width: 300) == [0, 400])
    }

    @Test func clampsAtScreenRightEdge() {
        #expect(horizontal(.extendRight, x: 650, width: 300) == [650, 350])
    }

    @Test func atScreenRightEdgeIsNoOp() {
        #expect(horizontal(.extendRight, x: 500, width: 500) == [500, 500])
    }

    @Test func widerThanScreenFitsToScreen() {
        #expect(horizontal(.extendRight, x: -100, width: 1200) == [0, 1000])
    }

    @Test func hangingOffLeftEdgeIsPulledInThenExtended() {
        #expect(horizontal(.extendRight, x: -100, width: 300) == [0, 400])
    }

    @Test func hangingOffRightEdgeIsPulledInOnly() {
        #expect(horizontal(.extendRight, x: 800, width: 300) == [700, 300])
    }

    @Test func extendsOnNegativeOriginScreen() {
        #expect(horizontal(.extendRight, x: -800, width: 300, on: leftSecondary) == [-800, 400])
    }

    @Test func clampsAtNegativeOriginScreenEdge() {
        #expect(horizontal(.extendRight, x: -350, width: 300, on: leftSecondary) == [-350, 350])
    }

    @Test func keepsVerticalFrame() {
        let result = Layout.frame(after: .extendRight, window: window(x: 200, width: 300), screen: screen, stepPercent: 10, centerWidthPercent: 52)
        #expect(result.minY == windowY)
        #expect(result.height == windowHeight)
    }
}

@Suite struct FillAndHeight {
    @Test func fillMatchesScreen() {
        let result = Layout.frame(after: .fill, window: window(x: 123, width: 456), screen: screen, stepPercent: 10, centerWidthPercent: 52)
        #expect(result == screen)
    }

    @Test func fullHeightKeepsHorizontalFrame() {
        let display = CGRect(x: 80, y: 25, width: 1360, height: 850)
        let start = CGRect(x: 123, y: 300, width: 456, height: 200)
        let result = Layout.frame(after: .fullHeight, window: start, screen: display, stepPercent: 10, centerWidthPercent: 52)
        #expect(result == CGRect(x: 123, y: 25, width: 456, height: 850))
    }
}

@Suite struct OffsetDisplays {
    let dockOnLeft = CGRect(x: 80, y: 0, width: 1360, height: 875)
    let leftSecondary = CGRect(x: -1920, y: 0, width: 1920, height: 1080)

    @Test func growLeftJustifiedOnOffsetScreen() {
        #expect(horizontal(.grow, x: 80, width: 400, on: dockOnLeft) == [80, 536])
    }

    @Test func growRightJustifiedOnOffsetScreen() {
        #expect(horizontal(.grow, x: 1040, width: 400, on: dockOnLeft) == [904, 536])
    }

    @Test func moveLeftJustifiesAtOffsetEdge() {
        #expect(horizontal(.moveLeft, x: 300, width: 400, on: dockOnLeft) == [80, 400])
    }

    @Test func moveRightOnNegativeOriginScreen() {
        #expect(horizontal(.moveRight, x: -800, width: 600, on: leftSecondary) == [-600, 600])
    }

    @Test func moveRightStaysOnItsScreen() {
        #expect(horizontal(.moveRight, x: -1900, width: 600, on: leftSecondary) == [-1300, 600])
    }
}

@Suite struct Normalization {
    @Test func windowHangingOffLeftEdgeIsPulledIn() {
        #expect(horizontal(.grow, x: -300, width: 400) == [0, 500])
    }

    @Test func windowWiderThanScreenIsClamped() {
        #expect(horizontal(.shrink, x: -50, width: 1200) == [0, 900])
    }

    @Test func windowHangingOffRightEdgeIsPulledIn() {
        #expect(horizontal(.moveRight, x: 900, width: 400) == [700, 300])
    }
}

@Suite struct Rounding {
    @Test func stepRoundsToWholePoints() {
        let wideScreen = CGRect(x: 0, y: 0, width: 1001, height: 800)
        #expect(horizontal(.shrink, x: 0, width: 500, stepPercent: 1, on: wideScreen) == [0, 490])
    }

    @Test func halfPointSplitRoundsToWholePoints() {
        #expect(horizontal(.grow, x: 200, width: 200, stepPercent: 1, on: CGRect(x: 0, y: 0, width: 500, height: 800)) == [198, 205])
    }
}

@Suite struct Center {
    func centered(on display: CGRect) -> CGRect {
        let start = CGRect(x: display.minX + 10, y: display.minY + 10, width: 300, height: 200)
        return Layout.frame(after: .center, window: start, screen: display, stepPercent: 25, centerWidthPercent: 52)
    }

    @Test func primaryScreen() {
        let primary = CGRect(x: 0, y: 25, width: 1440, height: 875)
        #expect(centered(on: primary) == CGRect(x: 346, y: 25, width: 749, height: 875))
    }

    @Test func offsetSecondaryScreen() {
        let secondary = CGRect(x: 1440, y: 0, width: 2560, height: 1415)
        #expect(centered(on: secondary) == CGRect(x: 2055, y: 0, width: 1331, height: 1415))
    }

    @Test func ignoresStartingWindowAndStep() {
        let wideWindow = CGRect(x: 900, y: 300, width: 900, height: 100)
        let result = Layout.frame(after: .center, window: wideWindow, screen: screen, stepPercent: 1, centerWidthPercent: 52)
        #expect(result == centered(on: screen))
    }

    @Test func customWidth() {
        let primary = CGRect(x: 0, y: 25, width: 1440, height: 875)
        let start = CGRect(x: 10, y: 35, width: 300, height: 200)
        let result = Layout.frame(after: .center, window: start, screen: primary, stepPercent: 25, centerWidthPercent: 70)
        #expect(result == CGRect(x: 216, y: 25, width: 1008, height: 875))
    }

    @Test func refusedWidthStaysCenteredAndOnScreen() {
        let laptop = CGRect(x: 0, y: 25, width: 1280, height: 775)
        #expect(Layout.centeredX(width: 1000, in: laptop) == 140)
        #expect(Layout.centeredX(width: 230, in: laptop) == 525)
        #expect(Layout.centeredX(width: 1500, in: laptop) == 0)
    }
}

func extendUp(y: CGFloat, height: CGFloat, on display: CGRect = screen) -> [CGFloat] {
    let start = CGRect(x: display.minX + 300, y: display.minY + y, width: 400, height: height)
    let result = Layout.frame(after: .extendUp, window: start, screen: display, stepPercent: 10, centerWidthPercent: 52)
    #expect(result.minX == start.minX && result.width == start.width)
    return [result.minY - display.minY, result.height]
}

@Suite struct ExtendUp {
    @Test func growsTopByHeightStep() {
        #expect(extendUp(y: 100, height: 400) == [100, 480])
    }

    @Test func clampsAtScreenTop() {
        #expect(extendUp(y: 100, height: 650) == [100, 700])
    }

    @Test func alreadyAtTopIsUnchanged() {
        #expect(extendUp(y: 400, height: 400) == [400, 400])
    }

    @Test func tallerThanScreenFitsToScreen() {
        #expect(extendUp(y: 100, height: 900) == [0, 800])
    }

    @Test func partlyBelowScreenMovesUpThenExtends() {
        #expect(extendUp(y: -50, height: 400) == [0, 480])
    }

    @Test func usesSecondaryDisplayBounds() {
        let secondary = CGRect(x: 1000, y: -300, width: 1000, height: 800)
        #expect(extendUp(y: 100, height: 400, on: secondary) == [100, 480])
        #expect(extendUp(y: 100, height: 650, on: secondary) == [100, 700])
    }
}

@Suite struct ExtendDown {
    let display = CGRect(x: 80, y: 25, width: 1360, height: 850)

    func extendDown(_ start: CGRect, stepPercent: Int = 10, on screen: CGRect) -> CGRect {
        Layout.frame(after: .extendDown, window: start, screen: screen, stepPercent: stepPercent, centerWidthPercent: 52)
    }

    @Test func fullStepKeepsTopEdge() {
        let start = CGRect(x: 123, y: 400, width: 456, height: 300)
        #expect(extendDown(start, on: screen) == CGRect(x: 123, y: 320, width: 456, height: 380))
    }

    @Test func stepUsesModePercentOfHeight() {
        let start = CGRect(x: 123, y: 400, width: 456, height: 300)
        #expect(extendDown(start, stepPercent: 25, on: screen) == CGRect(x: 123, y: 200, width: 456, height: 500))
    }

    @Test func partialStepClampsToBottom() {
        let start = CGRect(x: 123, y: 50, width: 456, height: 300)
        #expect(extendDown(start, on: screen) == CGRect(x: 123, y: 0, width: 456, height: 350))
    }

    @Test func atBottomIsUnchanged() {
        let start = CGRect(x: 123, y: 26, width: 456, height: 300)
        #expect(extendDown(start, on: display) == start)
    }

    @Test func tallerThanScreenFitsToScreen() {
        let start = CGRect(x: 123, y: -100, width: 456, height: 2000)
        #expect(extendDown(start, on: display) == CGRect(x: 123, y: 25, width: 456, height: 850))
    }

    @Test func offsetDisplayClampsToItsBottom() {
        let start = CGRect(x: 200, y: 600, width: 500, height: 200)
        #expect(extendDown(start, on: display) == CGRect(x: 200, y: 515, width: 500, height: 285))
        let nearBottom = CGRect(x: 200, y: 60, width: 500, height: 200)
        #expect(extendDown(nearBottom, on: display) == CGRect(x: 200, y: 25, width: 500, height: 235))
    }

    @Test func offScreenHorizontallyLeavesXAndWidth() {
        let start = CGRect(x: -300, y: 400, width: 3000, height: 300)
        let result = extendDown(start, on: display)
        #expect(result.minX == -300)
        #expect(result.width == 3000)
    }
}

@Test func onlyVerticalActionsAreNotHorizontal() {
    let vertical = WindowAction.allCases.filter { !$0.isHorizontal }
    #expect(vertical == [.fullHeight, .extendUp, .extendDown])
}
