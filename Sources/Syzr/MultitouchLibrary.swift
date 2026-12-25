import CoreFoundation
import Darwin
import SyzrCore

struct MultitouchLibrary {
    typealias Device = UnsafeRawPointer
    typealias FrameCallback = @convention(c) (Device?, UnsafeRawPointer?, Int32, Double, Int32) -> Int32

    private typealias CreateList = @convention(c) () -> Unmanaged<CFArray>?
    private typealias ChangeCallback = @convention(c) (Device, FrameCallback) -> Void
    private typealias Start = @convention(c) (Device, Int32) -> Int32
    private typealias Stop = @convention(c) (Device) -> Int32
    private typealias ReadSurfaceSize = @convention(c) (Device, UnsafeMutablePointer<Int32>, UnsafeMutablePointer<Int32>) -> Int32

    private static let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"

    private let createList: CreateList
    private let registerCallback: ChangeCallback
    private let unregisterCallback: ChangeCallback
    private let startDevice: Start
    private let stopDevice: Stop
    private let readSurfaceSize: ReadSurfaceSize

    init?() {
        guard let library = dlopen(Self.path, RTLD_NOW) else { return nil }

        func function<Signature>(_ name: String, as signature: Signature.Type) -> Signature? {
            dlsym(library, name).map { unsafeBitCast($0, to: signature) }
        }

        guard let createList = function("MTDeviceCreateList", as: CreateList.self),
              let registerCallback = function("MTRegisterContactFrameCallback", as: ChangeCallback.self),
              let unregisterCallback = function("MTUnregisterContactFrameCallback", as: ChangeCallback.self),
              let startDevice = function("MTDeviceStart", as: Start.self),
              let stopDevice = function("MTDeviceStop", as: Stop.self),
              let readSurfaceSize = function("MTDeviceGetSensorSurfaceDimensions", as: ReadSurfaceSize.self)
        else { return nil }
        self.createList = createList
        self.registerCallback = registerCallback
        self.unregisterCallback = unregisterCallback
        self.startDevice = startDevice
        self.stopDevice = stopDevice
        self.readSurfaceSize = readSurfaceSize
    }

    func connectedDevices() -> CFArray? {
        createList()?.takeRetainedValue()
    }

    func trackpads(in devices: CFArray) -> [Device] {
        let connected = (0..<CFArrayGetCount(devices)).compactMap { CFArrayGetValueAtIndex(devices, $0) }
        return connected.filter(isTrackpad)
    }

    func start(_ device: Device, callback: FrameCallback) -> Bool {
        registerCallback(device, callback)
        let hasStarted = startDevice(device, 0) == 0
        if !hasStarted {
            unregisterCallback(device, callback)
        }
        return hasStarted
    }

    func stop(_ device: Device, callback: FrameCallback) {
        unregisterCallback(device, callback)
        _ = stopDevice(device)
    }

    private func isTrackpad(_ device: Device) -> Bool {
        var width: Int32 = 0
        var height: Int32 = 0
        let status = readSurfaceSize(device, &width, &height)
        let isWiderThanTall = width > height
        return status == 0 && isWiderThanTall
    }
}

enum TouchFrame {
    private static let contactStride = 96
    private static let idOffset = 16
    private static let stateOffset = 20
    private static let xOffset = 32
    private static let yOffset = 36
    private static let makingTouch: Int32 = 3
    private static let touching: Int32 = 4

    static func touchingFingers(in contacts: UnsafeRawPointer?, count: Int32) -> [TouchingFinger] {
        guard let contacts, count > 0 else { return [] }
        return (0..<Int(count)).compactMap { index in
            let contact = contacts + index * contactStride
            let state = contact.load(fromByteOffset: stateOffset, as: Int32.self)
            guard state == makingTouch || state == touching else { return nil }
            let id = contact.load(fromByteOffset: idOffset, as: Int32.self)
            let x = contact.load(fromByteOffset: xOffset, as: Float.self)
            let y = contact.load(fromByteOffset: yOffset, as: Float.self)
            return TouchingFinger(id: Int(id), x: Double(x), y: Double(y))
        }
    }
}
