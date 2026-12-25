import SwiftUI
import SyzrCore

struct GeneralPane: View {
    @ObservedObject var model: SettingsModel
    @State private var reloadConfirmation: UUID?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("General").font(.headline)
                if let problem = model.problem {
                    ProblemBanner(problem: problem, reload: model.reload)
                }
                if let loginItem = model.loginItem {
                    VStack(spacing: 0) {
                        LaunchAtLoginRow(loginItem: loginItem)
                        if let updater = model.updater {
                            Divider()
                            AutomaticUpdatesRow(updater: updater)
                        }
                    }
                    .settingsCard()
                }
                RepeatIntervalRow(seconds: $model.repeatInterval).settingsCard()
                CenterWidthRow(model: model).settingsCard()
                if let saveError = model.saveError {
                    Text(saveError).foregroundStyle(.red)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Configuration file").font(.headline)
                    VStack(spacing: 0) {
                        SettingRow(title: "config.json", detail: "Holds your modes and shortcuts.") {
                            Button("Open Config…") { ConfigFile.open() }
                        }
                        Divider()
                        SettingRow(title: "Apply changes from disk", detail: "Use after editing config.json by hand.") {
                            if reloadConfirmation != nil {
                                ReloadedLabel()
                            }
                            Button("Reload Config", action: reloadAndConfirm)
                        }
                    }
                    .settingsCard()
                }
            }
            .padding(20)
        }
        .presentsInfoTips(from: model)
        .task(id: reloadConfirmation) { await dismissReloadConfirmation() }
    }

    private func reloadAndConfirm() {
        model.reload()
        reloadConfirmation = model.problem == nil ? UUID() : nil
    }

    private func dismissReloadConfirmation() async {
        guard reloadConfirmation != nil else { return }
        do {
            try await Task.sleep(for: .seconds(2))
            reloadConfirmation = nil
        } catch {}
    }
}

private struct LaunchAtLoginRow: View {
    @ObservedObject var loginItem: LoginItem

    var body: some View {
        SettingRow(title: "Launch at Login", detail: "Start SYZR when you log in.") {
            Toggle("Launch at Login", isOn: Binding(get: { loginItem.isEnabled }, set: loginItem.setEnabled))
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

private struct AutomaticUpdatesRow: View {
    @ObservedObject var updater: AppUpdater

    var body: some View {
        SettingRow(title: "Automatically check for updates", detail: "Checks when SYZR starts, then once a day.") {
            Toggle("Automatically check for updates", isOn: $updater.checksAutomatically)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

private struct RepeatIntervalRow: View {
    @SwiftUI.Binding var seconds: Double

    var body: some View {
        SettingRow(title: "Shortcut repeat interval", detail: "How often a held move, grow, shrink or extend shortcut repeats.") {
            TextField("Seconds", value: $seconds, format: .number.precision(.fractionLength(2)))
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: 56)
            Stepper(
                "Shortcut repeat interval",
                value: $seconds,
                in: RepeatInterval.minimumSeconds...RepeatInterval.maximumSeconds,
                step: RepeatInterval.stepSeconds
            )
            .labelsHidden()
            Text("seconds").foregroundStyle(.secondary)
        }
    }
}

private struct CenterWidthRow: View {
    @ObservedObject var model: SettingsModel
    @State private var typedWidth = Config.defaultCenterWidth
    @FocusState private var isEditingWidth: Bool

    private var centerWidth: SwiftUI.Binding<Int> {
        SwiftUI.Binding(get: { model.config.centerWidth }, set: model.setCenterWidth)
    }

    private func saveTypedWidth() {
        guard typedWidth != model.config.centerWidth else { return }
        model.setCenterWidth(typedWidth)
        typedWidth = model.config.centerWidth
    }

    var body: some View {
        SettingRow(title: "Center width", detail: "Width the Center shortcut uses.") {
            InfoIcon(model: model, action: .center)
        } control: {
            HStack(spacing: 6) {
                TextField("Center width", value: $typedWidth, format: .number)
                    .labelsHidden()
                    .onAppear { typedWidth = model.config.centerWidth }
                    .focused($isEditingWidth)
                    .onSubmit(saveTypedWidth)
                    .onChange(of: isEditingWidth) { if !$0 { saveTypedWidth() } }
                    .onChange(of: model.config.centerWidth) { typedWidth = $0 }
                    .multilineTextAlignment(.trailing)
                    .frame(width: 48)
                Text("%")
                Stepper("Center width", value: centerWidth, in: Config.centerWidthRange)
                    .labelsHidden()
            }
            .disabled(model.isReadOnly)
        }
    }
}

private struct ReloadedLabel: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark").foregroundStyle(.green)
            Text("Reloaded").foregroundStyle(.secondary)
        }
    }
}

private struct SettingRow<TitleAccessory: View, Control: View>: View {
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
