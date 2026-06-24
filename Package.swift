// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "ParallelView",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "ParallelViewCore", targets: ["ParallelViewCore"]),
        .executable(name: "ParallelView", targets: ["ParallelViewApp"])
    ],
    targets: [
        .target(name: "ParallelViewCore"),
        .executableTarget(
            name: "ParallelViewApp",
            dependencies: ["ParallelViewCore"]
        ),
        .testTarget(
            name: "ParallelViewCoreTests",
            dependencies: ["ParallelViewCore"]
        )
    ]
)
