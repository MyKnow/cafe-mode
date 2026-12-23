// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CafeMode",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "CafeMode", path: "Sources"),
        .testTarget(name: "CafeModeTests", dependencies: ["CafeMode"], path: "Tests", exclude: ["drawn-face.png"]),
    ]
)
