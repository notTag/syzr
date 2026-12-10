import Carbon.HIToolbox
import os

private let log = Logger(subsystem: "com.syzr.app", category: "hotkeys")

struct HotKey {
    let keyCode: Int
    let extraModifiers: Int
    let action: () -> Void

    init(_ keyCode: Int, plus extraModifiers: Int = 0, action: @escaping () -> Void) {
        self.keyCode = keyCode
        self.extraModifiers = extraModifiers
        self.action = action
    }
}

final class HotKeyCenter {
    private static let signature: OSType = 0x53_59_5A_52
    private static let baseModifiers = controlKey | optionKey | cmdKey

    private var actions: [UInt32: () -> Void] = [:]

    func register(_ hotKeys: [HotKey]) {
        installHandler()
        for (index, hotKey) in hotKeys.enumerated() {
            let id = UInt32(index + 1)
            let modifiers = UInt32(Self.baseModifiers | hotKey.extraModifiers)
            var reference: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
            let status = RegisterEventHotKey(UInt32(hotKey.keyCode), modifiers, hotKeyID, GetEventDispatcherTarget(), 0, &reference)
            if status == noErr {
                actions[id] = hotKey.action
            } else {
                log.error("Hotkey \(hotKey.keyCode) unavailable: \(status)")
            }
        }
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
