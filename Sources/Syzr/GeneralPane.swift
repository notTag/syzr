import SwiftUI

struct GeneralPane: View {
    @ObservedObject var model: SettingsModel
    @State private var reloadConfirmation: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("General").font(.headline)
            if let problem = model.problem {
                ProblemBanner(problem: problem, reload: model.reload)
            }
            if let loginItem = model.loginItem {
                LaunchAtLoginRow(loginItem: loginItem).settingsCard()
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
            Spacer()
        }
        .padding(20)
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

private struct ReloadedLabel: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "checkmark").foregroundStyle(.green)
            Text("Reloaded").foregroundStyle(.secondary)
        }
    }
}

private struct SettingRow<Control: View>: View {
    let title: String
    let detail: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            control
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
