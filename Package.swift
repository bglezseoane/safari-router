// swift-tools-version: 6.0
import PackageDescription

// Run the tests with `scripts/test.sh`: plain `swift test` builds them but
// cannot run Swift Testing without Xcode.
let package = Package(
    name: "SafariRouter",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "RouterCore"),
        .executableTarget(
            name: "SafariRouter",
            dependencies: ["RouterCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "RouterCoreTests", dependencies: ["RouterCore"]),
    ]
)
