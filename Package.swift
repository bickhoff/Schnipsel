// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Schnipsel",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SchnipselCore"),
        .executableTarget(
            name: "Schnipsel",
            dependencies: ["SchnipselCore"],
            // Apple Intelligence gibt es erst ab macOS 26: schwach binden, damit die App auch davor startet.
            linkerSettings: [.unsafeFlags(["-Xlinker", "-weak_framework", "-Xlinker", "FoundationModels"])]
        ),
        .testTarget(name: "SchnipselCoreTests", dependencies: ["SchnipselCore"]),
    ]
)
