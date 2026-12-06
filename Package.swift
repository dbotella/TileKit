// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TileKit",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "TileKit", targets: ["TileKit"]),
        .executable(name: "tilectl", targets: ["tilectl"]),
        .executable(name: "tilekitd", targets: ["tilekitd"]),
        .executable(name: "TileKitApp", targets: ["TileKitApp"]),
    ],
    targets: [
        .target(
            name: "TileKit",
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .executableTarget(
            name: "tilectl",
            dependencies: ["TileKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .executableTarget(
            name: "tilekitd",
            dependencies: ["TileKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .executableTarget(
            name: "TileKitApp",
            dependencies: ["TileKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
        .testTarget(
            name: "TileKitTests",
            dependencies: ["TileKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6),
            ]
        ),
    ]
)
