// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "Goldie",
    platforms: [.macOS(.v11)],
    targets: [
        .target(name: "GoldieCore"),
        .executableTarget(name: "Goldie", dependencies: ["GoldieCore"]),
    ]
)
