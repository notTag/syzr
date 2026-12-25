// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Syzr",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0"),
    ],
    targets: [
        .target(name: "SyzrCore", resources: [.process("Resources")]),
        .executableTarget(
            name: "Syzr",
            dependencies: ["SyzrCore", .product(name: "Sparkle", package: "Sparkle")],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
        .testTarget(name: "SyzrCoreTests", dependencies: ["SyzrCore"]),
    ]
)
