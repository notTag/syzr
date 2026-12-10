public enum Mode: Int, CaseIterable, Sendable {
    case one = 1
    case two = 2
    case five = 5
    case ten = 10
    case twentyFive = 25

    public static let fallback = Mode.five

    public init(stored: Int) {
        self = Mode(rawValue: stored) ?? .fallback
    }

    public var percent: Int { rawValue }

    public var title: String { "\(percent)%" }

    public var next: Mode {
        let all = Mode.allCases
        let nextIndex = (all.firstIndex(of: self)! + 1) % all.count
        return all[nextIndex]
    }
}
