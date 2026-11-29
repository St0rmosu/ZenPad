// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ZenPad",
    platforms: [
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "ZenPad",
            targets: ["ZenPad"]
        ),
    ],
    targets: [
        .target(
            name: "ZenPad",
            resources: [
                .process("Resources")
            ]
        ),
    ]
)
