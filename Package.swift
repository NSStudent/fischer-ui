// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "FischerUI",
    platforms: [
        .iOS(.v18),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "FischerUI",
            targets: ["FischerUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/NSStudent/fischer-core.git", branch: "main"),
        .package(url: "https://github.com/chesskit-app/chesskit-engine.git", from: "0.5.0")
    ],
    targets: [
        .target(
            name: "FischerUI",
            dependencies: [
                   .product(name: "FischerCore", package: "fischer-core"),
                   .product(name: "ChessKitEngine", package: "chesskit-engine")
               ],
            resources: [
                    .process("Assets.xcassets")
                ]
        ),
        .testTarget(
            name: "FischerUITests",
            dependencies: ["FischerUI"]
        )
    ]
)
