// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AIdolCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(name: "AIdolCore", targets: ["AIdolCore"]),
    ],
    targets: [
        .target(
            name: "AIdolCore",
            path: "Sources/AIdolCore"
        ),
        .testTarget(
            name: "AIdolCoreTests",
            dependencies: ["AIdolCore"],
            path: "Tests/AIdolCoreTests"
        ),
    ]
)
