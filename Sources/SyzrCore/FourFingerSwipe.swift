public enum SwipeDirection: Sendable {
    case left, right
}

public struct TouchingFinger: Equatable, Sendable {
    public let id: Int
    public let x: Double
    public let y: Double

    public init(id: Int, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

public struct FourFingerSwipeRecognizer: Sendable {
    public static let fingerCount = 4
    public static let minimumTravel = 0.10
    public static let horizontalDominance = 2.0

    private enum Phase {
        case idle
        case tracking(start: [Int: TouchingFinger])
        case waitingForLift
    }

    private enum Verdict {
        case undecided, vertical
        case swipe(SwipeDirection)
    }

    private var phase = Phase.idle

    public init() {}

    public mutating func process(_ fingers: [TouchingFinger]) -> SwipeDirection? {
        if fingers.isEmpty {
            phase = .idle
            return nil
        }
        if case .waitingForLift = phase { return nil }
        if fingers.count > Self.fingerCount {
            phase = .waitingForLift
            return nil
        }
        guard fingers.count == Self.fingerCount else {
            phase = .idle
            return nil
        }
        guard case .tracking(let start) = phase, Set(start.keys) == Set(fingers.map(\.id)) else {
            phase = .tracking(start: Dictionary(fingers.map { ($0.id, $0) }) { first, _ in first })
            return nil
        }
        switch Self.judge(fingers, from: start) {
        case .undecided:
            return nil
        case .vertical:
            phase = .waitingForLift
            return nil
        case .swipe(let direction):
            phase = .waitingForLift
            return direction
        }
    }

    private static func judge(_ fingers: [TouchingFinger], from start: [Int: TouchingFinger]) -> Verdict {
        let horizontalTravels = fingers.map { $0.x - (start[$0.id]?.x ?? $0.x) }
        let verticalTravels = fingers.map { $0.y - (start[$0.id]?.y ?? $0.y) }
        let horizontalTravel = average(horizontalTravels)
        let verticalTravel = average(verticalTravels)
        let horizontalDistance = abs(horizontalTravel)
        let verticalDistance = abs(verticalTravel)

        if verticalDistance >= minimumTravel && verticalDistance > horizontalDistance {
            return .vertical
        }
        let isFarEnough = horizontalDistance >= minimumTravel
        let isMostlyHorizontal = horizontalDistance >= horizontalDominance * verticalDistance
        let fingersMoveTogether = horizontalTravels.allSatisfy { $0 * horizontalTravel > 0 }
        guard isFarEnough && isMostlyHorizontal && fingersMoveTogether else { return .undecided }
        return .swipe(horizontalTravel < 0 ? .left : .right)
    }

    private static func average(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(values.count)
    }
}
