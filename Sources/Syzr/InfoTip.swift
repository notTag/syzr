import SwiftUI
import SyzrCore

private struct VisibleTip {
    let text: String
    let iconBounds: Anchor<CGRect>
}

private struct VisibleTipKey: PreferenceKey {
    static let defaultValue: VisibleTip? = nil

    static func reduce(value: inout VisibleTip?, nextValue: () -> VisibleTip?) {
        value = value ?? nextValue()
    }
}

struct InfoIcon: View {
    @ObservedObject var model: SettingsModel
    let action: HotKeyAction
    @FocusState private var isFocused: Bool
    @Environment(\.controlActiveState) private var windowActivity

    private var isShowingTip: Bool {
        windowActivity == .key && model.infoTip.visibleAction == action
    }

    private var explanation: String {
        action.explanation(centerWidth: model.config.centerWidth)
    }

    var body: some View {
        Button {} label: {
            Image(systemName: "info.circle")
                .foregroundStyle(isShowingTip ? .primary : .secondary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .contentShape(.focusEffect, Circle())
        .focused($isFocused)
        .onHover { model.infoTip.setHovered($0, for: action) }
        .onChange(of: isFocused) { model.infoTip.setFocused($0, for: action) }
        .accessibilityLabel("About \(action.label)")
        .accessibilityValue(explanation)
        .anchorPreference(key: VisibleTipKey.self, value: .bounds) { iconBounds in
            isShowingTip ? VisibleTip(text: explanation, iconBounds: iconBounds) : nil
        }
    }
}

private struct BubbleSurface: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    private var fill: Color {
        Color(nsColor: colorScheme == .dark ? .windowBackgroundColor : .controlBackgroundColor)
    }

    func body(content: Content) -> some View {
        let outline = RoundedRectangle(cornerRadius: 6)
        content
            .background(outline.fill(fill).shadow(color: .black.opacity(0.2), radius: 6, y: 3))
            .overlay(outline.stroke(Color(nsColor: .separatorColor)))
    }
}

private struct InfoBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.callout)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(width: 280, alignment: .leading)
            .bubbleSurface()
    }
}

private struct InfoBubbleOverlay: View {
    let tip: VisibleTip
    private let iconGap: CGFloat = 5

    var body: some View {
        GeometryReader { viewport in
            let icon = viewport[tip.iconBounds]
            let visibleArea = CGRect(origin: .zero, size: viewport.size)
            if visibleArea.intersects(icon) {
                InfoBubble(text: tip.text)
                    .alignmentGuide(.leading) { _ in -icon.minX }
                    .alignmentGuide(.top) { bubble in
                        let topBelowIcon = icon.maxY + iconGap
                        let topAboveIcon = icon.minY - iconGap - bubble.height
                        let fitsBelow = topBelowIcon + bubble.height <= viewport.size.height
                        return fitsBelow ? -topBelowIcon : -topAboveIcon
                    }
                    .frame(width: viewport.size.width, height: viewport.size.height, alignment: .topLeading)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct InfoTipPresenter: ViewModifier {
    @ObservedObject var model: SettingsModel

    func body(content: Content) -> some View {
        ScrollViewReader { scrollProxy in
            content
                .onChange(of: model.infoTip.focusedAction) { focusedAction in
                    if let focusedAction {
                        scrollProxy.scrollTo(focusedAction)
                    }
                }
                .overlayPreferenceValue(VisibleTipKey.self) { tip in
                    if let tip {
                        InfoBubbleOverlay(tip: tip)
                    }
                }
        }
    }
}

extension View {
    func bubbleSurface() -> some View {
        modifier(BubbleSurface())
    }

    func presentsInfoTips(from model: SettingsModel) -> some View {
        modifier(InfoTipPresenter(model: model))
    }
}
