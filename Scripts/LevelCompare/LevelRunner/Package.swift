// swift-tools-version: 6.0
import PackageDescription

// Measurement runner: processes one file through LevelTrimCore in Just level mode.
// Depends on the repo package by relative path, so it works from any checkout.
let package = Package(
    name: "LevelRunner",
    platforms: [.macOS("27.0")],
    dependencies: [
        .package(path: "../../..")
    ],
    targets: [
        .executableTarget(
            name: "LevelRunner",
            dependencies: [.product(name: "LevelTrimCore", package: "LevelTrim")]
        )
    ]
)
