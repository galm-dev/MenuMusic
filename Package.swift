// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuMusic",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "MenuMusic", targets: ["MenuMusic"])
    ],
    targets: [
        .executableTarget(
            name: "MenuMusic",
            path: "Sources/MenuMusic"
        ),
        .testTarget(
            name: "MenuMusicTests",
            dependencies: ["MenuMusic"],
            path: "Tests/MenuMusicTests"
        )
    ]
)
