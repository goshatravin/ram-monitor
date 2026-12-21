// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ram-monitor",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "RamMonitorCore"),
        .executableTarget(name: "ram-monitor", dependencies: ["RamMonitorCore"]),
        .testTarget(name: "RamMonitorCoreTests", dependencies: ["RamMonitorCore"]),
    ]
)
