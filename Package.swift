// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LogSheet",
    platforms: [.macOS(.v14)],
    targets: [
        // Contacts, validation, ADIF and the log file. Foundation only.
        .target(name: "LogCore"),
        // The SwiftUI app. Run ./build-app.sh to get LogSheet.app.
        .executableTarget(name: "LogSheet", dependencies: ["LogCore"]),
        .testTarget(name: "LogCoreTests", dependencies: ["LogCore"]),
    ]
)
