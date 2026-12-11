public struct ModeList: Equatable, Sendable {
    public static let freshInstallPercent = 5
    public static let validPercents = 1...100

    public let percents: [Int]

    public init?(_ percents: [Int]) {
        guard !percents.isEmpty else { return nil }
        var seen = Set<Int>()
        self.percents = percents.filter { seen.insert($0).inserted }
    }

    public func resolve(stored: Int) -> Int {
        if percents.contains(stored) {
            return stored
        }
        let isFreshInstall = stored == 0
        if isFreshInstall && percents.contains(Self.freshInstallPercent) {
            return Self.freshInstallPercent
        }
        return percents[0]
    }

    public func next(after percent: Int) -> Int {
        guard let index = percents.firstIndex(of: percent) else { return percents[0] }
        let nextIndex = (index + 1) % percents.count
        return percents[nextIndex]
    }

    public static func title(_ percent: Int) -> String {
        "\(percent)%"
    }
}
