import Carbon.HIToolbox
import Foundation

public struct TouchpadGesture: Hashable, Sendable {
    public let direction: SwipeDirection
    public let modifiers: Int
    public let action: HotKeyAction

    private static let extendModifiers = controlKey | optionKey | cmdKey

    public static let all = [
        TouchpadGesture(direction: .left, modifiers: 0, action: .moveLeft),
        TouchpadGesture(direction: .right, modifiers: 0, action: .moveRight),
        TouchpadGesture(direction: .left, modifiers: extendModifiers, action: .extendLeft),
        TouchpadGesture(direction: .right, modifiers: extendModifiers, action: .extendRight),
    ]

    public static func action(for direction: SwipeDirection, modifiers: Int) -> HotKeyAction? {
        all.first { $0.direction == direction && $0.modifiers == modifiers }?.action
    }

    public var symbols: String {
        let swipe = direction == .left ? "← Swipe left" : "→ Swipe right"
        let modifierSymbols = KeyCombo.symbols(forModifiers: modifiers)
        return modifierSymbols.isEmpty ? swipe : "\(modifierSymbols) + \(swipe)"
    }

    public var spokenDescription: String {
        let swipe = direction == .left ? "Swipe left with three fingers" : "Swipe right with three fingers"
        let modifierNames = KeyCombo.spokenNames(forModifiers: modifiers)
        guard !modifierNames.isEmpty else { return swipe }
        return "\(swipe) while holding \(modifierNames.formatted(.list(type: .and).locale(Locale(identifier: "en_US"))))"
    }
}
