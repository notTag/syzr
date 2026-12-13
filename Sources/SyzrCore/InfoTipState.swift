public struct InfoTipState: Equatable, Sendable {
    private var hoveredAction: HotKeyAction?
    public private(set) var focusedAction: HotKeyAction?

    public init() {}

    public var visibleAction: HotKeyAction? { hoveredAction ?? focusedAction }

    public mutating func setHovered(_ isHovered: Bool, for action: HotKeyAction) {
        Self.update(&hoveredAction, isActive: isHovered, action: action)
    }

    public mutating func setFocused(_ isFocused: Bool, for action: HotKeyAction) {
        Self.update(&focusedAction, isActive: isFocused, action: action)
    }

    public mutating func dismiss() {
        hoveredAction = nil
        focusedAction = nil
    }

    private static func update(_ current: inout HotKeyAction?, isActive: Bool, action: HotKeyAction) {
        if isActive {
            current = action
        } else if current == action {
            current = nil
        }
    }
}
