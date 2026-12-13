import AppKit
import Carbon.HIToolbox
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "hotkeys")

struct HotKey {
    let combo: KeyCombo
    let name: String
    let repeatsWhileHeld: Bool
    let action: () -> Void

    var isStillPressed: Bool {
        let heldModifiers = NSEvent.modifierFlags.carbonModifiers
        let modifiersHeld = heldModifiers & combo.modifiers == combo.modifiers
        let keyHeld = CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(combo.keyCode))
        return modifiersHeld && keyHeld
    }
}

enum StoredRepeatInterval {
    private static let key = "repeatInterval"

    static var seconds: Double {
        get {
            let stored = UserDefaults.standard.object(forKey: key) as? Double
            return stored.map(RepeatInterval.clamped) ?? RepeatInterval.defaultSeconds
        }
        set {
            UserDefaults.standard.set(RepeatInterval.clamped(newValue), forKey: key)
        }
    }
}

final class HotKeyCenter {
    private static let signature: OSType = 0x53_59_5A_52

    private var hotKeys: [UInt32: HotKey] = [:]
    private var registrations: [EventHotKeyRef] = []
    private var heldKeys = HeldKeys<UInt32>()
    private var repeatTimers: [UInt32: Timer] = [:]

    init() {
        installHandler()
    }

    @discardableResult
    func replaceAll(with newHotKeys: [HotKey]) -> Set<KeyCombo> {
        unregisterAll()
        var failedCombos = Set<KeyCombo>()
        for (index, hotKey) in newHotKeys.enumerated() {
            let id = UInt32(index + 1)
            var reference: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
            let keyCode = UInt32(hotKey.combo.keyCode)
            let modifiers = UInt32(hotKey.combo.modifiers)
            let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetEventDispatcherTarget(), 0, &reference)
            if status == noErr, let reference {
                hotKeys[id] = hotKey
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
        hotKeys.removeAll()
        repeatTimers.values.forEach { $0.invalidate() }
        repeatTimers.removeAll()
        heldKeys.releaseAll()
    }

    private func press(_ id: UInt32) {
        guard let hotKey = hotKeys[id], heldKeys.press(id) else { return }
        hotKey.action()
        repeatTimers[id] = Timer.scheduledTimer(withTimeInterval: StoredRepeatInterval.seconds, repeats: true) { [weak self] _ in
            guard hotKey.isStillPressed else {
                self?.release(id)
                return
            }
            if hotKey.repeatsWhileHeld {
                hotKey.action()
            }
        }
    }

    private func release(_ id: UInt32) {
        heldKeys.release(id)
        repeatTimers.removeValue(forKey: id)?.invalidate()
    }

    private func installHandler() {
        let keyEvents = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]
        let center = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, center in
            guard let event, let center else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            let hotKeyCenter = Unmanaged<HotKeyCenter>.fromOpaque(center).takeUnretainedValue()
            if GetEventKind(event) == UInt32(kEventHotKeyReleased) {
                hotKeyCenter.release(hotKeyID.id)
            } else {
                hotKeyCenter.press(hotKeyID.id)
            }
            return noErr
        }, keyEvents.count, keyEvents, center, nil)
    }
}

extension NSEvent.ModifierFlags {
    var carbonModifiers: Int {
        let flagMasks: [(NSEvent.ModifierFlags, Int)] = [
            (.control, controlKey), (.option, optionKey), (.command, cmdKey), (.shift, shiftKey),
        ]
        return flagMasks.filter { contains($0.0) }.reduce(0) { $0 | $1.1 }
    }
}
