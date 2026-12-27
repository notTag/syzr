import AppKit
import Carbon.HIToolbox
import SwiftUI
import SyzrCore

enum SettingsSection: CaseIterable {
    case general, keybindings, touchpad, about

    var title: String {
        switch self {
        case .general: return "General"
        case .keybindings: return "Keybindings"
        case .touchpad: return "Touchpad bindings"
        case .about: return "About"
        }
    }

    var symbolName: String {
        switch self {
        case .general: return "gearshape"
        case .keybindings: return "keyboard"
        case .touchpad: return "hand.draw"
        case .about: return "info.circle"
        }
    }
}

final class SettingsModel: ObservableObject {
    struct Slot: Equatable {
        let action: HotKeyAction
        let index: Int?
    }

    @Published var section = SettingsSection.keybindings {
        didSet {
            stopRecording()
            infoTip.dismiss()
        }
    }
    @Published var config = Config.defaults
    @Published var problem: ConfigProblem?
    @Published private(set) var saveError: String?
    @Published var unregisteredCombos: Set<KeyCombo> = []
    @Published private(set) var recordingSlot: Slot?
    @Published private(set) var isRecordingSwipeModifiers = false
    @Published private(set) var recordingProblem: String?
    private var largestHeldSwipeModifiers = 0
    @Published var infoTip = InfoTipState()
    @Published var repeatInterval = StoredRepeatInterval.seconds {
        didSet {
            let clampedInterval = RepeatInterval.clamped(repeatInterval)
            if repeatInterval != clampedInterval {
                repeatInterval = clampedInterval
            }
            StoredRepeatInterval.seconds = clampedInterval
        }
    }

    var swipesAreAvailable = true
    let updater: AppUpdater?
    let loginItem = LoginItem.forRunningAppBundle()
    var save: (Config) throws -> Void = { _ in }
    var reload: () -> Void = {}
    var setHotKeysSuspended: (Bool) -> Void = { _ in }

    init(updater: AppUpdater?) {
        self.updater = updater
    }

    var isReadOnly: Bool { problem != nil }

    var isRecording: Bool { recordingSlot != nil || isRecordingSwipeModifiers }

    func startRecording(_ slot: Slot) {
        guard beginRecording() else { return }
        recordingSlot = slot
    }

    func startRecordingSwipeModifiers() {
        guard beginRecording() else { return }
        isRecordingSwipeModifiers = true
    }

    private func beginRecording() -> Bool {
        guard !isReadOnly else { return false }
        if !isRecording {
            setHotKeysSuspended(true)
        }
        clearRecordingState()
        return true
    }

    func stopRecording() {
        guard isRecording else { return }
        clearRecordingState()
        setHotKeysSuspended(false)
    }

    private func clearRecordingState() {
        recordingSlot = nil
        isRecordingSwipeModifiers = false
        largestHeldSwipeModifiers = 0
        recordingProblem = nil
    }

    func recordSwipeModifiers(held modifiers: Int) {
        guard isRecordingSwipeModifiers else { return }
        if modifiers.nonzeroBitCount > largestHeldSwipeModifiers.nonzeroBitCount {
            largestHeldSwipeModifiers = modifiers
        }
        let allReleased = modifiers == 0
        guard allReleased, largestHeldSwipeModifiers != 0 else { return }
        let recordedModifiers = largestHeldSwipeModifiers
        stopRecording()
        applyToLatestConfig { $0.withTouchpadModifiers(recordedModifiers) }
    }

    func recordSwipeModifierKey(keyCode: Int, modifiers: Int) {
        guard isRecordingSwipeModifiers else { return }
        let isPlainKey = modifiers == 0
        if isPlainKey && keyCode == kVK_Escape {
            stopRecording()
            return
        }
        if isPlainKey && keyCode == kVK_Delete {
            stopRecording()
            applyToLatestConfig { $0.withTouchpadModifiers(Config.defaultTouchpadModifiers) }
            return
        }
        recordingProblem = "Modifiers only"
    }

    func record(keyCode: Int, modifiers: Int) {
        guard let slot = recordingSlot else { return }
        let isPlainKey = modifiers == 0
        if isPlainKey && keyCode == kVK_Escape {
            stopRecording()
            return
        }
        if isPlainKey && keyCode == kVK_Delete {
            stopRecording()
            remove(slot)
            return
        }
        do {
            let combo = try KeyCombo.recorded(keyCode: keyCode, modifiers: modifiers)
            stopRecording()
            place(combo, in: slot)
        } catch {
            recordingProblem = (error as? ConfigError)?.message
        }
    }

    func remove(_ slot: Slot) {
        guard let removedCombo = combo(in: slot) else { return }
        updateCombos(for: slot.action) { combos in
            if let index = combos.firstIndex(of: removedCombo) {
                combos.remove(at: index)
            }
        }
    }

    func setCombos(_ combos: [KeyCombo], for action: HotKeyAction) {
        updateCombos(for: action) { $0 = combos }
    }

    func resetAll() {
        applyToLatestConfig { $0.resettingBindings() }
    }

    func setCenterWidth(_ percent: Int) {
        let range = Config.centerWidthRange
        let clamped = min(max(percent, range.lowerBound), range.upperBound)
        applyToLatestConfig { $0.withCenterWidth(clamped) }
    }

    func setTouchpadSwipes(_ isOn: Bool) {
        applyToLatestConfig { $0.withTouchpadSwipes(isOn) }
    }

    func setTouchpadFingers(_ fingerCount: Int) {
        applyToLatestConfig { $0.withTouchpadFingers(fingerCount) }
    }

    private func applyToLatestConfig(_ edit: (Config) -> Config) {
        reload()
        guard !isReadOnly else { return }
        do {
            try save(edit(config))
            saveError = nil
        } catch {
            saveError = "Couldn't save config.json: \(error.localizedDescription)"
        }
    }

    private func updateCombos(for action: HotKeyAction, _ update: (inout [KeyCombo]) -> Void) {
        applyToLatestConfig { latest in
            var combos = latest.combos(for: action)
            update(&combos)
            return latest.replacingCombos(combos, for: action)
        }
    }

    private func combo(in slot: Slot) -> KeyCombo? {
        slot.index.map { config.combos(for: slot.action)[$0] }
    }

    private func place(_ combo: KeyCombo, in slot: Slot) {
        let replacedCombo = self.combo(in: slot)
        updateCombos(for: slot.action) { combos in
            if let replacedCombo, let index = combos.firstIndex(of: replacedCombo) {
                combos[index] = combo
            } else {
                combos.append(combo)
            }
        }
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let model: SettingsModel
    private var eventMonitor: Any?

    private lazy var window: NSWindow = {
        let styleMask: NSWindow.StyleMask = [.titled, .closable]
        let windowFrame = NSRect(x: 0, y: 0, width: 776, height: 620)
        let contentSize = NSWindow.contentRect(forFrameRect: windowFrame, styleMask: styleMask).size
        let settingsView = SettingsView(model: model).frame(width: contentSize.width, height: contentSize.height)
        let window = NSWindow(contentViewController: NSHostingController(rootView: settingsView))
        window.title = "SYZR Settings"
        window.styleMask = styleMask
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("SettingsWindow")
        return window
    }()

    init(model: SettingsModel) {
        self.model = model
        super.init()
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged, .leftMouseDown]) { [weak self] event in
            self?.intercept(event)
        }
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) {
        model.reload()
        model.loginItem?.refresh()
    }

    func windowDidResignKey(_ notification: Notification) {
        model.stopRecording()
        model.infoTip.dismiss()
    }

    func windowWillClose(_ notification: Notification) {
        model.stopRecording()
        if !anotherWindowIsOpen {
            NSApp.hide(nil)
        }
    }

    private var anotherWindowIsOpen: Bool {
        NSApp.windows.contains { candidate in
            candidate !== window && candidate.isVisible && candidate.styleMask.contains(.titled)
        }
    }

    private func intercept(_ event: NSEvent) -> NSEvent? {
        guard model.isRecording else { return dismissInfoTip(with: event) }
        let keyCode = Int(event.keyCode)
        let modifiers = event.modifierFlags.carbonModifiers
        switch (event.type, model.isRecordingSwipeModifiers) {
        case (.leftMouseDown, _):
            model.stopRecording()
            return event
        case (.flagsChanged, false):
            return event
        case (.flagsChanged, true):
            model.recordSwipeModifiers(held: modifiers)
        case (_, true):
            model.recordSwipeModifierKey(keyCode: keyCode, modifiers: modifiers)
        default:
            model.record(keyCode: keyCode, modifiers: modifiers)
        }
        return nil
    }

    private func dismissInfoTip(with event: NSEvent) -> NSEvent? {
        let isPlainEscape = event.type == .keyDown
            && Int(event.keyCode) == kVK_Escape
            && event.modifierFlags.carbonModifiers == 0
        guard isPlainEscape, model.infoTip.visibleAction != nil, event.window === window else { return event }
        model.infoTip.dismiss()
        return nil
    }
}

private struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @FocusState private var sidebarIsFocused: Bool

    private var selectedSection: SwiftUI.Binding<SettingsSection?> {
        SwiftUI.Binding(get: { model.section }, set: { model.section = $0 ?? model.section })
    }

    var body: some View {
        HStack(spacing: 0) {
            List(SettingsSection.allCases, id: \.self, selection: selectedSection) { section in
                Label(section.title, systemImage: section.symbolName)
            }
            .listStyle(.sidebar)
            .focused($sidebarIsFocused)
            .onAppear { sidebarIsFocused = true }
            .frame(width: 215)
            Divider()
            selectedPane.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var selectedPane: some View {
        switch model.section {
        case .general: GeneralPane(model: model)
        case .keybindings: KeybindingsPane(model: model)
        case .touchpad: TouchpadPane(model: model)
        case .about: AboutPane()
        }
    }
}

extension View {
    func settingsCard() -> some View {
        let outline = RoundedRectangle(cornerRadius: 8)
        return background(outline.fill(Color(nsColor: .controlBackgroundColor)))
            .clipShape(outline)
            .overlay(outline.stroke(Color(nsColor: .separatorColor)))
    }

    func hoverHighlight() -> some View {
        modifier(HoverHighlight())
    }
}

private struct HoverHighlight: ViewModifier {
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .background(isHovered ? Color.primary.opacity(0.05) : Color.clear)
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

private struct KeybindingsPane: View {
    @ObservedObject var model: SettingsModel
    @State private var confirmingResetAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                if let problem = model.problem {
                    ProblemBanner(problem: problem, reload: model.reload)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Keyboard Shortcuts").font(.headline)
                    Text("Changes apply immediately and are saved to config.json.").foregroundStyle(.secondary)
                    if let saveError = model.saveError {
                        Text(saveError).foregroundStyle(.red)
                    }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(HotKeyAction.allCases, id: \.self) { action in
                            VStack(spacing: 0) {
                                if action != HotKeyAction.allCases.first {
                                    Divider()
                                }
                                ActionRow(model: model, action: action)
                            }
                        }
                    }
                }
                .settingsCard()
                .presentsInfoTips(from: model)
                ModifierLegend()
            }
            .padding(20)
            Divider()
            HStack {
                Spacer()
                Button("Reset All to Defaults…") { confirmingResetAll = true }
                    .disabled(model.isReadOnly)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .confirmationDialog("Reset all shortcuts to the defaults?", isPresented: $confirmingResetAll) {
            Button("Reset All", role: .destructive) { model.resetAll() }
        } message: {
            Text("Modes are not changed.")
        }
    }
}

struct ModifierLegend: View {
    private let entries = [("⌃", "Control"), ("⌥", "Option"), ("⇧", "Shift"), ("⌘", "Command")]

    var body: some View {
        HStack(spacing: 16) {
            ForEach(entries, id: \.0) { glyph, name in
                Text("\(glyph) \(name)")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

struct ProblemBanner: View {
    let problem: ConfigProblem
    let reload: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(problem.title)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
            .font(.headline)
            Text(problem.detail).font(.callout.monospaced())
            Text("Shortcuts are read-only until config.json is fixed.").font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("Open Config…") { ConfigFile.open() }
                Button("Reload Config", action: reload)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.red.opacity(0.1)))
    }
}

private struct RowNote: Hashable {
    let text: String
    let color: Color
    let warns: Bool
}

private struct ActionRow: View {
    @ObservedObject var model: SettingsModel
    let action: HotKeyAction

    private var combos: [KeyCombo] { model.config.combos(for: action) }
    private var defaultCombos: [KeyCombo] { Config.defaultCombos(for: action) }
    private var isDefault: Bool { combos == defaultCombos }
    private var isAddingCombo: Bool { model.recordingSlot == SettingsModel.Slot(action: action, index: nil) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            HStack(spacing: 6) {
                Text(action.label)
                InfoIcon(model: model, action: action)
            }
            .padding(.top, 3)
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                if combos.isEmpty {
                    unboundSlot
                } else {
                    ForEach(Array(combos.enumerated()), id: \.offset) { index, combo in
                        slot(index: index, combo: combo)
                    }
                    if isAddingCombo {
                        slot(index: nil, combo: nil)
                    }
                }
            }
            .disabled(model.isReadOnly)
            Button("Reset") { model.setCombos(defaultCombos, for: action) }
                .buttonStyle(.plain)
                .foregroundStyle(isDefault ? Color.secondary : Color.accentColor)
                .disabled(isDefault || model.isReadOnly)
                .padding(.top, 3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .hoverHighlight()
    }

    @ViewBuilder
    private var unboundSlot: some View {
        HStack {
            slot(index: nil, combo: nil)
            if !defaultCombos.isEmpty && !isAddingCombo {
                Button("Use default " + defaultCombos.map(\.symbols).joined(separator: ", ")) {
                    model.setCombos(defaultCombos, for: action)
                }
                .buttonStyle(.link)
            }
        }
    }

    private func slot(index: Int?, combo: KeyCombo?) -> some View {
        let slot = SettingsModel.Slot(action: action, index: index)
        let isRecording = model.recordingSlot == slot
        let notes = isRecording ? recordingNotes : comboNotes(index: index, combo: combo)
        return VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 6) {
                if notes.contains(where: \.warns) {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                }
                ComboField(text: combo?.symbols ?? "None", isRecording: isRecording, isUnbound: combo == nil) {
                    model.startRecording(slot)
                }
                if !combos.isEmpty {
                    slotButtons(slot)
                }
            }
            ForEach(notes, id: \.self) { note in
                Text(note.text).font(.caption).foregroundStyle(note.color)
            }
        }
    }

    private func slotButtons(_ slot: SettingsModel.Slot) -> some View {
        HStack(spacing: 6) {
            if combos.count > 1 && slot.index != nil {
                Button { model.remove(slot) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Remove this shortcut")
            }
            if slot.index == combos.count - 1 && !isAddingCombo {
                Button { model.startRecording(.init(action: action, index: nil)) } label: { Image(systemName: "plus.circle") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Add another shortcut")
            }
        }
        .frame(width: 40, alignment: .leading)
    }

    private var recordingNotes: [RowNote] {
        if let problem = model.recordingProblem {
            return [RowNote(text: problem, color: .red, warns: false)]
        }
        return [RowNote(text: "Esc to cancel · ⌫ to clear", color: .secondary, warns: false)]
    }

    private func comboNotes(index: Int?, combo: KeyCombo?) -> [RowNote] {
        guard let index, let combo else { return [] }
        var notes: [RowNote] = []
        let bindingIndices = model.config.bindings.indices.filter { model.config.bindings[$0].action == action }
        if let duplicateNote = model.config.duplicateNote(forBindingAt: bindingIndices[index]) {
            notes.append(RowNote(text: duplicateNote, color: .orange, warns: true))
        }
        if model.unregisteredCombos.contains(combo) {
            notes.append(RowNote(text: "Couldn't register. Another app may be using this shortcut.", color: .red, warns: false))
        }
        return notes
    }
}

struct ComboField: View {
    let text: String
    let isRecording: Bool
    let isUnbound: Bool
    var recordingPrompt = "Type shortcut…"
    let startRecording: () -> Void

    var body: some View {
        Button(action: startRecording) {
            Text(isRecording ? recordingPrompt : text)
                .foregroundStyle(isRecording ? Color.accentColor : isUnbound ? .secondary : .primary)
                .frame(width: 130)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isRecording ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: isRecording ? 2 : 1)
        )
    }
}
