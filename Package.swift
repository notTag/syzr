// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Syzr",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "SyzrCore", resources: [.process("Resources")]),
        .executableTarget(name: "Syzr", dependencies: ["SyzrCore"]),
        .testTarget(name: "SyzrCoreTests", dependencies: ["SyzrCore"]),
    ]
)
