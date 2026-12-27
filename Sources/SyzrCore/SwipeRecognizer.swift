public enum SwipeDirection: Sendable {
    case left, right, up, down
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

public struct SwipeRecognizer: Sendable {
    public let fingerCount: Int
    public static let minimumHorizontalTravel = 0.10
    public static let minimumVerticalTravel = 0.15
    public static let axisDominance = 2.0

    private enum Phase {
        case idle
        case tracking(start: [Int: TouchingFinger])
        case waitingForLift
    }

    private var phase = Phase.idle

    public init(fingerCount: Int = 3) {
        self.fingerCount = fingerCount
    }

    public mutating func process(_ fingers: [TouchingFinger]) -> SwipeDirection? {
        if fingers.isEmpty {
            phase = .idle
            return nil
        }
        if case .waitingForLift = phase { return nil }
        if fingers.count > fingerCount {
            phase = .waitingForLift
            return nil
        }
        guard fingers.count == fingerCount else {
            phase = .idle
            return nil
        }
        guard case .tracking(let start) = phase, Set(start.keys) == Set(fingers.map(\.id)) else {
            phase = .tracking(start: Dictionary(fingers.map { ($0.id, $0) }) { first, _ in first })
            return nil
        }
        guard let direction = Self.direction(of: fingers, from: start) else { return nil }
        phase = .waitingForLift
        return direction
    }

    private static func direction(of fingers: [TouchingFinger], from start: [Int: TouchingFinger]) -> SwipeDirection? {
        let horizontalTravels = fingers.map { $0.x - (start[$0.id]?.x ?? $0.x) }
        let verticalTravels = fingers.map { $0.y - (start[$0.id]?.y ?? $0.y) }
        let horizontalTravel = average(horizontalTravels)
        let verticalTravel = average(verticalTravels)
        let horizontalDistance = abs(horizontalTravel)
        let verticalDistance = abs(verticalTravel)

        let isHorizontal = horizontalDistance >= minimumHorizontalTravel
            && horizontalDistance >= axisDominance * verticalDistance
        if isHorizontal && moveTogether(horizontalTravels) {
            return horizontalTravel < 0 ? .left : .right
        }
        let isVertical = verticalDistance >= minimumVerticalTravel
            && verticalDistance >= axisDominance * horizontalDistance
        if isVertical && moveTogether(verticalTravels) {
            return verticalTravel < 0 ? .down : .up
        }
        return nil
    }

    private static func moveTogether(_ travels: [Double]) -> Bool {
        travels.allSatisfy { $0 > 0 } || travels.allSatisfy { $0 < 0 }
    }

    private static func average(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(values.count)
    }
}
