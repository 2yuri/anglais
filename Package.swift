// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Anglais",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "AnglaisCore"),
        .executableTarget(name: "Anglais", dependencies: ["AnglaisCore"]),
        .testTarget(name: "AnglaisCoreTests", dependencies: ["AnglaisCore"]),
    ]
)
