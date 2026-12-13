public enum RepeatInterval {
    public static let defaultSeconds = 0.2
    public static let minimumSeconds = 0.05
    public static let maximumSeconds = 2.0
    public static let stepSeconds = 0.05

    public static func clamped(_ seconds: Double) -> Double {
        guard seconds.isFinite else { return defaultSeconds }
        let bounded = min(max(seconds, minimumSeconds), maximumSeconds)
        let stepsPerSecond = (1 / stepSeconds).rounded()
        let wholeSteps = (bounded * stepsPerSecond).rounded()
        return wholeSteps / stepsPerSecond
    }
}

public struct HeldKeys<Key: Hashable> {
    private var held: Set<Key> = []

    public init() {}

    public mutating func press(_ key: Key) -> Bool {
        held.insert(key).inserted
    }

    public mutating func release(_ key: Key) {
        held.remove(key)
    }

    public mutating func releaseAll() {
        held.removeAll()
    }
}

extension HotKeyAction {
    public var repeatsWhileHeld: Bool {
        switch self {
        case .grow, .shrink, .moveLeft, .moveRight, .extendLeft, .extendRight, .extendUp, .extendDown:
            return true
        case .cycleMode, .fill, .fullHeight, .center, .displayNext, .displayPrevious, .restore:
            return false
        }
    }
}
