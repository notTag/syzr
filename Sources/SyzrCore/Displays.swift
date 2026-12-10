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

    static func overlapArea(_ first: CGRect, _ second: CGRect) -> CGFloat {
        let overlap = first.intersection(second)
        return overlap.isNull ? 0 : overlap.width * overlap.height
    }
}
