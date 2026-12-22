// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MemoryBar",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "MemoryBar"),
        .testTarget(name: "MemoryBarTests", dependencies: ["MemoryBar"])
    ]
)
