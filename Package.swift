// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TrackpadPlus",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CMultitouch"),
        .target(name: "GestureCore"),
        .executableTarget(name: "TrackpadPlus", dependencies: ["CMultitouch", "GestureCore"]),
        .testTarget(name: "GestureCoreTests", dependencies: ["GestureCore"]),
    ]
)
