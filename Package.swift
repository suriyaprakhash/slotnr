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
    targets: [
        .executableTarget(
            name: "Slotnr",
            path: "Sources/Slotnr"
        )
    ]
)
