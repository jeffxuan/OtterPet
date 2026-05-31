// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "OtterPet",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "OtterPet", targets: ["OtterPet"])
    ],
    targets: [
        .executableTarget(
            name: "OtterPet",
            resources: [
                .copy("Resources")
            ]
        )
    ]
)

