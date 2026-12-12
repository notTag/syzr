import CoreGraphics

public struct OriginalFrames<WindowKey: Hashable> {
    private var framesByWindow: [WindowKey: CGRect] = [:]

    public init() {}

    public mutating func saveIfAbsent(_ frame: CGRect, for window: WindowKey) {
        guard framesByWindow[window] == nil else { return }
        framesByWindow[window] = frame
    }

    public mutating func take(for window: WindowKey) -> CGRect? {
        framesByWindow.removeValue(forKey: window)
    }

    public mutating func removeAll(where isGone: (WindowKey) -> Bool) {
        framesByWindow = framesByWindow.filter { !isGone($0.key) }
    }
}
