// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "StatusBarMonitor",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "StatusBarMonitor",
            targets: ["StatusBarMonitor"]
        )
    ],
    targets: [
        .executableTarget(
            name: "StatusBarMonitor"
        )
    ]
)
