import CoreGraphics

public enum WindowAction: CaseIterable, Sendable {
    case grow, shrink, moveLeft, moveRight, extendLeft, extendRight, fill, fullHeight, center, extendUp, extendDown

    public var isHorizontal: Bool {
        switch self {
        case .extendUp, .extendDown, .fullHeight: false
        default: true
        }
    }
}

public enum Layout {
    public static let minWidth: CGFloat = 200
    public static let justifiedTolerance: CGFloat = 2

    public static func frame(
        after action: WindowAction,
        window: CGRect,
        screen: CGRect,
        stepPercent: Int,
        centerWidthPercent: Int
    ) -> CGRect {
        let fitted = fitHorizontally(window, in: screen)
        let step = (screen.width * CGFloat(stepPercent) / 100).rounded()
        let verticalStep = (screen.height * CGFloat(stepPercent) / 100).rounded()
        let result: CGRect
        switch action {
        case .grow: result = grow(fitted, in: screen, by: step)
        case .shrink: result = shrink(fitted, in: screen, by: step)
        case .moveRight: result = moveRight(fitted, in: screen, step: step)
        case .moveLeft: result = moveLeft(fitted, in: screen, step: step)
        case .extendLeft: result = extendLeft(fitted, in: screen, by: step)
        case .extendRight: result = extendRight(fitted, in: screen, by: step)
        case .fill: result = screen
        case .fullHeight: result = fullHeight(window, in: screen)
        case .center: result = centerColumn(in: screen, widthPercent: centerWidthPercent)
        case .extendUp: result = extendUp(window, in: screen, by: verticalStep)
        case .extendDown: result = extendDown(window, in: screen, by: verticalStep)
        }
        return rounded(result)
    }

    static func fitHorizontally(_ window: CGRect, in screen: CGRect) -> CGRect {
        let width = min(window.width, screen.width)
        let maxOriginX = screen.maxX - width
        let x = min(max(window.minX, screen.minX), maxOriginX)
        return CGRect(x: x, y: window.minY, width: width, height: window.height)
    }

    static func fitVertically(_ window: CGRect, in screen: CGRect) -> CGRect {
        let height = min(window.height, screen.height)
        let maxOriginY = screen.maxY - height
        let y = min(max(window.minY, screen.minY), maxOriginY)
        return CGRect(x: window.minX, y: y, width: window.width, height: height)
    }

    static func isBottomJustified(_ window: CGRect, in screen: CGRect) -> Bool {
        window.minY - screen.minY <= justifiedTolerance
    }

    static func isLeftJustified(_ window: CGRect, in screen: CGRect) -> Bool {
        abs(window.minX - screen.minX) <= justifiedTolerance
    }

    static func isRightJustified(_ window: CGRect, in screen: CGRect) -> Bool {
        abs(window.maxX - screen.maxX) <= justifiedTolerance
    }

    static func grow(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let width = min(window.width + step, screen.width)
        if isLeftJustified(window, in: screen) {
            return withHorizontal(window, x: screen.minX, width: width)
        }
        if isRightJustified(window, in: screen) {
            return withHorizontal(window, x: screen.maxX - width, width: width)
        }
        let centeredX = window.midX - width / 2
        let x = min(max(centeredX, screen.minX), screen.maxX - width)
        return withHorizontal(window, x: x, width: width)
    }

    static func extendLeft(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let newLeft = max(window.minX - step, screen.minX)
        return withHorizontal(window, x: newLeft, width: window.maxX - newLeft)
    }

    static func extendRight(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let newRight = min(window.maxX + step, screen.maxX)
        return withHorizontal(window, x: window.minX, width: newRight - window.minX)
    }

    static func shrink(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let width = shrunkWidth(window.width, by: step)
        if isLeftJustified(window, in: screen) {
            return withHorizontal(window, x: screen.minX, width: width)
        }
        if isRightJustified(window, in: screen) {
            return withHorizontal(window, x: screen.maxX - width, width: width)
        }
        return withHorizontal(window, x: window.midX - width / 2, width: width)
    }

    static func moveRight(_ window: CGRect, in screen: CGRect, step: CGFloat) -> CGRect {
        if isRightJustified(window, in: screen) {
            let width = shrunkWidth(window.width, by: step)
            return withHorizontal(window, x: screen.maxX - width, width: width)
        }
        let movedX = window.maxX
        let wouldOverflow = movedX + window.width > screen.maxX
        let x = wouldOverflow ? screen.maxX - window.width : movedX
        return withHorizontal(window, x: x, width: window.width)
    }

    static func moveLeft(_ window: CGRect, in screen: CGRect, step: CGFloat) -> CGRect {
        if isLeftJustified(window, in: screen) {
            let width = shrunkWidth(window.width, by: step)
            return withHorizontal(window, x: screen.minX, width: width)
        }
        let movedX = window.minX - window.width
        let wouldOverflow = movedX < screen.minX
        let x = wouldOverflow ? screen.minX : movedX
        return withHorizontal(window, x: x, width: window.width)
    }

    static func fullHeight(_ window: CGRect, in screen: CGRect) -> CGRect {
        CGRect(x: window.minX, y: screen.minY, width: window.width, height: screen.height)
    }

    static func centerColumn(in screen: CGRect, widthPercent: Int) -> CGRect {
        let width = (screen.width * CGFloat(widthPercent) / 100).rounded()
        let x = centeredX(width: width, in: screen)
        return CGRect(x: x, y: screen.minY, width: width, height: screen.height)
    }

    public static func centeredX(width: CGFloat, in screen: CGRect) -> CGFloat {
        let x = screen.midX - width / 2
        return max(x, screen.minX).rounded()
    }

    static func extendUp(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let fitted = fitVertically(window, in: screen)
        let top = min(fitted.maxY + step, screen.maxY)
        return CGRect(x: fitted.minX, y: fitted.minY, width: fitted.width, height: top - fitted.minY)
    }

    static func extendDown(_ window: CGRect, in screen: CGRect, by step: CGFloat) -> CGRect {
        let fitted = fitVertically(window, in: screen)
        if isBottomJustified(fitted, in: screen) { return fitted }
        let bottom = max(fitted.minY - step, screen.minY)
        return CGRect(x: fitted.minX, y: bottom, width: fitted.width, height: fitted.maxY - bottom)
    }

    static func shrunkWidth(_ width: CGFloat, by step: CGFloat) -> CGFloat {
        guard width > minWidth else { return width }
        return max(width - step, minWidth)
    }

    static func withHorizontal(_ window: CGRect, x: CGFloat, width: CGFloat) -> CGRect {
        CGRect(x: x, y: window.minY, width: width, height: window.height)
    }

    static func rounded(_ frame: CGRect) -> CGRect {
        CGRect(
            x: frame.minX.rounded(),
            y: frame.minY.rounded(),
            width: frame.width.rounded(),
            height: frame.height.rounded()
        )
    }
}
