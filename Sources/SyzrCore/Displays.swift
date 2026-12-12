import CoreGraphics

public enum Displays {
    public static func flipped(_ frame: CGRect, primaryHeight: CGFloat) -> CGRect {
        let flippedY = primaryHeight - (frame.minY + frame.height)
        return CGRect(x: frame.minX, y: flippedY, width: frame.width, height: frame.height)
    }

    public static func indexOfDisplay(holding window: CGRect, among displays: [CGRect]) -> Int? {
        let center = CGPoint(x: window.midX, y: window.midY)
        if let centerMatch = displays.firstIndex(where: { $0.contains(center) }) {
            return centerMatch
        }
        let overlaps = displays.map { overlapArea($0, window) }
        guard let largest = overlaps.max(), largest > 0 else { return nil }
        return overlaps.firstIndex(of: largest)
    }

    public static func displayOrder(_ frames: [CGRect]) -> [Int] {
        frames.indices.sorted { firstIndex, secondIndex in
            let first = frames[firstIndex]
            let second = frames[secondIndex]
            return first.minX == second.minX ? first.minY < second.minY : first.minX < second.minX
        }
    }

    public static func neighbor(of index: Int, step: Int, among frames: [CGRect]) -> Int? {
        guard frames.count >= 2 else { return nil }
        let order = displayOrder(frames)
        guard let position = order.firstIndex(of: index) else { return nil }
        let count = order.count
        let wrappedPosition = ((position + step) % count + count) % count
        return order[wrappedPosition]
    }

    public static func transfer(_ window: CGRect, from source: CGRect, to target: CGRect) -> CGRect {
        let normalized = snappedToJustifiedEdges(fit(window, in: source), in: source)
        let fractionX = (normalized.minX - source.minX) / source.width
        let fractionY = (normalized.minY - source.minY) / source.height
        let fractionWidth = normalized.width / source.width
        let fractionHeight = normalized.height / source.height
        let scaledWidth = fractionWidth * target.width
        let minimumWidth = min(normalized.width, Layout.minWidth)
        let flooredWidth = min(max(scaledWidth, minimumWidth), target.width)
        let scaled = CGRect(
            x: target.minX + fractionX * target.width,
            y: target.minY + fractionY * target.height,
            width: flooredWidth,
            height: fractionHeight * target.height
        )
        return Layout.rounded(fit(scaled, in: target))
    }

    static func snappedToJustifiedEdges(_ window: CGRect, in screen: CGRect) -> CGRect {
        let left = Layout.isLeftJustified(window, in: screen) ? screen.minX : window.minX
        let right = Layout.isRightJustified(window, in: screen) ? screen.maxX : window.maxX
        return CGRect(x: left, y: window.minY, width: right - left, height: window.height)
    }

    static func fit(_ window: CGRect, in screen: CGRect) -> CGRect {
        let horizontallyFitted = Layout.fitHorizontally(window, in: screen)
        let height = min(window.height, screen.height)
        let y = min(max(window.minY, screen.minY), screen.maxY - height)
        return CGRect(x: horizontallyFitted.minX, y: y, width: horizontallyFitted.width, height: height)
    }

    static func overlapArea(_ first: CGRect, _ second: CGRect) -> CGFloat {
        let overlap = first.intersection(second)
        return overlap.isNull ? 0 : overlap.width * overlap.height
    }
}
