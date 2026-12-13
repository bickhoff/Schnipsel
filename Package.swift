// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Schnipsel",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SchnipselCore"),
        .executableTarget(name: "Schnipsel", dependencies: ["SchnipselCore"]),
        .testTarget(name: "SchnipselCoreTests", dependencies: ["SchnipselCore"]),
    ]
)
