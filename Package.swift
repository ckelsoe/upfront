// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Keepaway",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "Core"),
        .executableTarget(
            name: "Keepaway",
            dependencies: ["Core"],
            swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)
