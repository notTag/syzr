import Carbon.HIToolbox
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "hotkeys")

struct HotKey {
    let combo: KeyCombo
    let name: String
    let action: () -> Void
}

final class HotKeyCenter {
    private static let signature: OSType = 0x53_59_5A_52

    private var actions: [UInt32: () -> Void] = [:]
    private var registrations: [EventHotKeyRef] = []

    init() {
        installHandler()
    }

    @discardableResult
    func replaceAll(with hotKeys: [HotKey]) -> Set<KeyCombo> {
        unregisterAll()
        var failedCombos = Set<KeyCombo>()
        for (index, hotKey) in hotKeys.enumerated() {
            let id = UInt32(index + 1)
            var reference: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
            let keyCode = UInt32(hotKey.combo.keyCode)
            let modifiers = UInt32(hotKey.combo.modifiers)
            let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetEventDispatcherTarget(), 0, &reference)
            if status == noErr, let reference {
                actions[id] = hotKey.action
                registrations.append(reference)
            } else {
                log.error("Hotkey \(hotKey.name, privacy: .public) unavailable: \(status)")
                failedCombos.insert(hotKey.combo)
            }
        }
        return failedCombos
    }

    private func unregisterAll() {
        registrations.forEach { UnregisterEventHotKey($0) }
        registrations.removeAll()
        actions.removeAll()
    }

    private func installHandler() {
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let center = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, center in
            guard let event, let center else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            Unmanaged<HotKeyCenter>.fromOpaque(center).takeUnretainedValue().actions[hotKeyID.id]?()
            return noErr
        }, 1, &pressed, center, nil)
    }
}
