// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SwanTree",
    platforms: [
        .macOS(.v10_15),
        .iOS(.v13),
        .tvOS(.v13),
        .watchOS(.v6)
    ],
    products: [
        .library(name: "SwanTree", targets: ["SwanTree"])
    ],
    dependencies: [
        .package(url: "https://github.com/SwanSuite/SwanCore", from: "1.2.0")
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
