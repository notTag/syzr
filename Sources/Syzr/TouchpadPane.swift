import AppKit
import SwiftUI
import SyzrCore

struct TouchpadPane: View {
    @ObservedObject var model: SettingsModel

    private var swipesAreOn: Bool {
        model.swipesAreAvailable && model.config.touchpadSwipes
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let problem = model.problem {
                    ProblemBanner(problem: problem, reload: model.reload)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Touchpad bindings").font(.headline)
                    Text("Swipe with three fingers to move or resize the focused window.")
                        .foregroundStyle(.secondary)
                    if let saveError = model.saveError {
                        Text(saveError).foregroundStyle(.red)
                    }
                }
                SwipesToggleRow(model: model, swipesAreOn: swipesAreOn).settingsCard()
                VStack(alignment: .leading, spacing: 8) {
                    Text("Gestures").font(.headline)
                    GestureList()
                        .opacity(swipesAreOn ? 1 : 0.4)
                        .settingsCard()
                }
                SpacesSwipeNote().settingsCard()
            }
            .padding(20)
        }
    }
}

private struct SwipesToggleRow: View {
    @ObservedObject var model: SettingsModel
    let swipesAreOn: Bool

    private var detail: String {
        model.swipesAreAvailable
            ? "Changes apply immediately and are saved to config.json."
            : "Swipes are unavailable on this version of macOS. Keyboard shortcuts still work."
    }

    var body: some View {
        SettingRow(title: "Three-finger swipes", detail: detail) {
            Toggle("Three-finger swipes", isOn: SwiftUI.Binding(get: { swipesAreOn }, set: model.setTouchpadSwipes))
                .toggleStyle(.switch)
                .labelsHidden()
                .disabled(model.isReadOnly || !model.swipesAreAvailable)
        }
    }
}

private struct GestureList: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(TouchpadGesture.all, id: \.self) { gesture in
                if gesture != TouchpadGesture.all.first {
                    Divider()
                }
                GestureRow(gesture: gesture)
            }
        }
    }
}

private struct GestureRow: View {
    let gesture: TouchpadGesture

    var body: some View {
        HStack(spacing: 12) {
            Text(gesture.action.label)
            Spacer()
            Text(gesture.symbols).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .hoverHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gesture.spokenDescription): \(gesture.action.label)")
    }
}

private struct SpacesSwipeNote: View {
    private static let trackpadSettings = URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")!

    private let advice = """
    macOS may also use these swipes. To stop both from happening, set “Swipe between spaces” \
    (“Swipe between full-screen applications” on older versions), “Mission Control” and “App Exposé” \
    to four fingers or Off in System Settings > Trackpad > More Gestures. \
    Swipes are ignored while three-finger drag is on.
    """

    var body: some View {
        HStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "info.circle").accessibilityHidden(true)
                Text(advice)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.secondary)
            Spacer()
            Button("Open Trackpad Settings…") { NSWorkspace.shared.open(Self.trackpadSettings) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .hoverHighlight()
    }
}
