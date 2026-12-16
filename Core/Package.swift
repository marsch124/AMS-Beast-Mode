// swift-tools-version: 5.9
// The rules of AMS Beast Mode: what a list and a task are, when a list is on, how the clock of a running
// Beast Mode is worked out, how two copies of the file become one. No screens here, so
// `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented lists.
import PackageDescription

let package = Package(
    name: "BeastCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "BeastCore", targets: ["BeastCore"])],
    targets: [
        .target(name: "BeastCore"),
        .testTarget(name: "BeastCoreTests", dependencies: ["BeastCore"]),
    ]
)
