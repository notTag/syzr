import Carbon.HIToolbox
import Foundation

public struct TouchpadGesture: Hashable, Sendable {
    public let direction: SwipeDirection
    public let modifiers: Int
    public let action: HotKeyAction

    public static let defaultExtendModifiers = controlKey | optionKey | cmdKey

    public static func all(extendModifiers: Int) -> [TouchpadGesture] {
        [
            TouchpadGesture(direction: .left, modifiers: 0, action: .moveLeft),
            TouchpadGesture(direction: .right, modifiers: 0, action: .moveRight),
            TouchpadGesture(direction: .up, modifiers: 0, action: .fill),
            TouchpadGesture(direction: .down, modifiers: 0, action: .center),
            TouchpadGesture(direction: .left, modifiers: extendModifiers, action: .extendLeft),
            TouchpadGesture(direction: .right, modifiers: extendModifiers, action: .extendRight),
        ]
    }

    public static func action(for direction: SwipeDirection, modifiers: Int, extendModifiers: Int) -> HotKeyAction? {
        let gestures = all(extendModifiers: extendModifiers)
        return gestures.first { $0.direction == direction && $0.modifiers == modifiers }?.action
    }

    public static func fingerWord(_ fingerCount: Int) -> String {
        fingerCount == 4 ? "four" : "three"
    }

    public var hasModifiers: Bool { modifiers != 0 }

    public var symbols: String {
        let swipe = "Swipe \(direction.arrow)"
        let modifierSymbols = KeyCombo.symbols(forModifiers: modifiers)
        return modifierSymbols.isEmpty ? swipe : "\(modifierSymbols) \(swipe)"
    }

    public func spokenDescription(fingers fingerCount: Int) -> String {
        let swipe = "Swipe \(direction.name) with \(Self.fingerWord(fingerCount)) fingers"
        let modifierNames = KeyCombo.spokenNames(forModifiers: modifiers)
        guard !modifierNames.isEmpty else { return swipe }
        return "\(swipe) while holding \(modifierNames.formatted(.list(type: .and).locale(Locale(identifier: "en_US"))))"
    }
}

private extension SwipeDirection {
    var name: String {
        switch self {
        case .left: return "left"
        case .right: return "right"
        case .up: return "up"
        case .down: return "down"
        }
    }

    var arrow: String {
        switch self {
        case .left: return "←"
        case .right: return "→"
        case .up: return "↑"
        case .down: return "↓"
        }
    }
}
