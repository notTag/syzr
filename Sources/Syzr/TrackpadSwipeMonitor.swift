import AppKit
import IOKit
import SyzrCore
import os

private let log = Logger(subsystem: "com.syzr.app", category: "trackpad")

final class TrackpadSwipeMonitor {
    private static weak var active: TrackpadSwipeMonitor?
    private static let settleDelay = 1.0

    private static let forwardFrame: MultitouchLibrary.FrameCallback = { device, contacts, count, _, _ in
        guard let device else { return 0 }
        let fingers = TouchFrame.touchingFingers(in: contacts, count: count)
        DispatchQueue.main.async {
            TrackpadSwipeMonitor.active?.receive(fingers, from: device)
        }
        return 0
    }

    var onSwipe: (SwipeDirection) -> Void = { _ in }

    var isEnabled = false {
        didSet {
            guard isEnabled != oldValue else { return }
            isEnabled ? startListening() : stopListening()
        }
    }

    var fingerCount = Config.defaultTouchpadFingers {
        didSet {
            guard fingerCount != oldValue else { return }
            for trackpad in recognizers.keys {
                recognizers[trackpad] = SwipeRecognizer(fingerCount: fingerCount)
            }
        }
    }

    var isAvailable: Bool { library != nil }

    private let library = MultitouchLibrary()
    private var connectedDevices: CFArray?
    private var recognizers: [MultitouchLibrary.Device: SwipeRecognizer] = [:]
    private var pendingRestart: DispatchWorkItem?
    private var deviceChangePort: IONotificationPortRef?

    init() {
        guard isAvailable else {
            log.error("MultitouchSupport unavailable: trackpad swipes are off")
            return
        }
        Self.active = self
        observeWake()
        observeDeviceChanges()
    }

    private func receive(_ fingers: [TouchingFinger], from device: MultitouchLibrary.Device) {
        guard let direction = recognizers[device]?.process(fingers) else { return }
        onSwipe(direction)
    }

    private func startListening() {
        guard let library, let devices = library.connectedDevices() else { return }
        connectedDevices = devices
        for trackpad in library.trackpads(in: devices) {
            guard library.start(trackpad, callback: Self.forwardFrame) else {
                log.error("Could not start a trackpad")
                continue
            }
            recognizers[trackpad] = SwipeRecognizer(fingerCount: fingerCount)
        }
        log.info("Listening to \(self.recognizers.count) trackpad(s)")
    }

    private func stopListening() {
        pendingRestart?.cancel()
        for trackpad in recognizers.keys {
            library?.stop(trackpad, callback: Self.forwardFrame)
        }
        recognizers.removeAll()
        releaseDevicesAfterRunningCallbacks()
    }

    private func releaseDevicesAfterRunningCallbacks() {
        let stoppedDevices = connectedDevices
        connectedDevices = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDelay) {
            withExtendedLifetime(stoppedDevices) {}
        }
    }

    private func restartOnceDevicesSettle() {
        pendingRestart?.cancel()
        let restart = DispatchWorkItem { [weak self] in
            guard let self, isEnabled else { return }
            stopListening()
            startListening()
        }
        pendingRestart = restart
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDelay, execute: restart)
    }

    private func observeWake() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.restartOnceDevicesSettle()
        }
    }

    private func observeDeviceChanges() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        deviceChangePort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let devicesChanged: IOServiceMatchingCallback = { _, services in
            TrackpadSwipeMonitor.consume(services)
            TrackpadSwipeMonitor.active?.restartOnceDevicesSettle()
        }
        for change in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var services: io_iterator_t = 0
            let multitouchDevices = IOServiceMatching("AppleMultitouchDevice")
            let status = IOServiceAddMatchingNotification(port, change, multitouchDevices, devicesChanged, nil, &services)
            if status == KERN_SUCCESS {
                Self.consume(services)
            } else {
                log.error("Could not watch for trackpad changes: \(status)")
            }
        }
    }

    private static func consume(_ services: io_iterator_t) {
        while case let service = IOIteratorNext(services), service != 0 {
            IOObjectRelease(service)
        }
    }
}
