// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Flick",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Flick", path: "Sources"),
        .testTarget(name: "FlickTests", dependencies: ["Flick"], path: "Tests"),
    ]
)
