import SwiftUI

struct SettingRow<TitleAccessory: View, Control: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let titleAccessory: TitleAccessory
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                    titleAccessory
                }
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            control
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .hoverHighlight()
    }
}

extension SettingRow where TitleAccessory == EmptyView {
    init(title: String, detail: String, @ViewBuilder control: () -> Control) {
        self.init(title: title, detail: detail, titleAccessory: { EmptyView() }, control: control)
    }
}
