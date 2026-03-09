// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "nihil",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
    ],
    targets: [
        // Thin executable — only main.swift. Imports NihilCore.
        .executableTarget(
            name: "nihil",
            dependencies: ["NihilCore"],
            path: "Sources/nihil"
        ),
        // All real logic lives here so it can be imported by test targets.
        .target(
            name: "NihilCore",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            path: "Sources/NihilCore"
        ),
        // Unit tests — fast, no app bundle required.
        .testTarget(
            name: "NihilCoreTests",
            dependencies: ["NihilCore"],
            path: "Tests/NihilCoreTests"
        ),
        // Integration tests — fire real notifications. Run with: make test-integration
        .testTarget(
            name: "NihilIntegrationTests",
            dependencies: ["NihilCore"],
            path: "Tests/NihilIntegrationTests"
        ),
    ]
)
