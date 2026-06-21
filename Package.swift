// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "Pomodrop",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Pomodrop", targets: ["Pomodrop"]),
        .library(name: "PomodropCore", targets: ["PomodropCore"])
    ],
    targets: [
        .target(name: "PomodropCore"),
        .executableTarget(
            name: "Pomodrop",
            dependencies: ["PomodropCore"]
        ),
        .testTarget(
            name: "PomodropCoreTests",
            dependencies: ["PomodropCore"]
        )
    ]
)
