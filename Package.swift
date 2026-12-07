// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Slotnr",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Slotnr", targets: ["Slotnr"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.4")
    ],
    targets: [
        .executableTarget(
            name: "Slotnr",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Slotnr"
        ),
        .testTarget(
            name: "SlotnrTests",
            dependencies: ["Slotnr"],
            path: "Tests/SlotnrTests"
        )
    ]
)
