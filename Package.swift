// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LevelTrim",
    platforms: [.macOS(.v14)],
    products: [.library(name: "LevelTrimCore", targets: ["LevelTrimCore"]),
               .executable(name: "LevelTrim", targets: ["LevelTrimApp"])],
    targets: [.target(name: "LevelTrimCore"),
              .executableTarget(name: "LevelTrimApp", dependencies: ["LevelTrimCore"]),
              .testTarget(name: "LevelTrimCoreTests", dependencies: ["LevelTrimCore"])]
)
