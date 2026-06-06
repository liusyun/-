// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "LearnPet",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "LearnPet"
        )
    ]
)
