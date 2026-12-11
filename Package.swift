// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SwanTree",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "SwanTree", targets: ["SwanTree"])
    ],
    dependencies: [
        .package(url: "https://github.com/SwanSuite/SwanCore", from: "1.0.0")
    ],
    targets: [
        .target(
            name: "SwanTree",
            dependencies: [.product(name: "SwanCore", package: "SwanCore")],
            path: "Sources"
        ),
        .testTarget(
            name: "SwanTreeTests",
            dependencies: [
                "SwanTree",
                .product(name: "SwanCore", package: "SwanCore")
            ],
            path: "Tests"
        )
    ]
)
