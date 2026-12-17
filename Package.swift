// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Upfront",
    platforms: [.macOS("26.0")],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.0")
    ],
    targets: [
        .target(name: "Core"),
        .executableTarget(
            name: "Upfront",
            dependencies: ["Core", .product(name: "Sparkle", package: "Sparkle")],
            swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)
