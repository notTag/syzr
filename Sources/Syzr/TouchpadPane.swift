import AppKit
import SwiftUI
import SyzrCore

struct TouchpadPane: View {
    @ObservedObject var model: SettingsModel

    private static let trackpadSettings = URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")!

    private var swipesAreOn: Bool {
        model.swipesAreAvailable && model.config.touchpadSwipes
    }

    private var gestures: [TouchpadGesture] {
        TouchpadGesture.all(extendModifiers: model.config.touchpadModifiers)
    }

    private var editingIsDisabled: Bool {
        model.isReadOnly || !model.swipesAreAvailable
    }

    private var subtitle: String {
        model.swipesAreAvailable
            ? "Changes apply immediately and are saved to config.json."
            : "Swipes are unavailable on this version of macOS. Keyboard shortcuts still work."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                if let problem = model.problem {
                    ProblemBanner(problem: problem, reload: model.reload)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Touchpad Gestures").font(.headline)
                    Text(subtitle).foregroundStyle(.secondary)
                    if let saveError = model.saveError {
                        Text(saveError).foregroundStyle(.red)
                    }
                }
                VStack(spacing: 0) {
                    ForEach(gestures, id: \.self) { gesture in
                        if gesture != gestures.first {
                            Divider()
                        }
                        GestureRow(model: model, gesture: gesture)
                    }
                }
                .opacity(swipesAreOn ? 1 : 0.4)
                .settingsCard()
                .presentsInfoTips(from: model)
                if model.isRecordingSwipeModifiers {
                    RecordingHint(problem: model.recordingProblem)
                }
                ModifierLegend()
                SpacesSwipeNote()
            }
            .padding(20)
            Spacer(minLength: 0)
            Divider()
            HStack {
                Toggle("Three-finger swipes", isOn: SwiftUI.Binding(get: { swipesAreOn }, set: model.setTouchpadSwipes))
                    .toggleStyle(.switch)
                    .disabled(editingIsDisabled)
                Spacer()
                Button("Open Trackpad Settings…") { NSWorkspace.shared.open(Self.trackpadSettings) }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }
}

private struct GestureRow: View {
    @ObservedObject var model: SettingsModel
    let gesture: TouchpadGesture

    private var isRecording: Bool { gesture.hasModifiers && model.isRecordingSwipeModifiers }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Text(gesture.action.label)
                InfoIcon(model: model, action: gesture.action)
            }
            Spacer()
            ComboField(
                text: gesture.symbols,
                isRecording: isRecording,
                isUnbound: false,
                recordingPrompt: "Hold modifiers…",
                startRecording: gesture.hasModifiers ? model.startRecordingSwipeModifiers : {}
            )
            .allowsHitTesting(gesture.hasModifiers)
            .disabled(model.isReadOnly)
            .accessibilityLabel("\(gesture.spokenDescription): \(gesture.action.label)")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .hoverHighlight()
    }
}

private struct RecordingHint: View {
    let problem: String?

    var body: some View {
        Text(problem ?? "Hold the modifiers for Extend, then release · Esc to cancel · ⌫ to reset")
            .font(.caption)
            .foregroundStyle(problem == nil ? Color.secondary : Color.red)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private struct SpacesSwipeNote: View {
    private var advice: String {
        """
        macOS may also use three-finger swipes. To stop both from happening, \
        set “Swipe between spaces” (“Swipe between full-screen applications” on older versions), \
        “Mission Control” and “App Exposé” to four fingers or Off in System Settings > Trackpad > More Gestures. \
        Swipes are ignored while three-finger drag is on.
        """
    }

    var body: some View {
        Label {
            Text(advice).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "info.circle").accessibilityHidden(true)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
