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
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.4"),
        .package(url: "https://github.com/firebase/firebase-ios-sdk", from: "13.0.0")
    ],
    targets: [
        .executableTarget(
            name: "Slotnr",
            dependencies: [
                .product(name: "Sparkle", package: "Sparkle"),
                .product(name: "FirebaseCore", package: "firebase-ios-sdk"),
                .product(name: "FirebaseAnalytics", package: "firebase-ios-sdk")
            ],
            path: "Sources/Slotnr",
            resources: [
                .copy("../../Resources/en.lproj"),
                .copy("../../Resources/es.lproj"),
                .copy("../../Resources/fr.lproj"),
                .copy("../../Resources/de.lproj"),
                .copy("../../Resources/zh.lproj"),
                .copy("../../Resources/ja.lproj"),
                .copy("../../Resources/ar.lproj"),
                .copy("../../Resources/pt.lproj"),
                .copy("../../Resources/ru.lproj"),
                .copy("../../Resources/hi.lproj"),
                .copy("../../Resources/ta.lproj"),
                .copy("../../Resources/te.lproj"),
                .copy("../../Resources/kn.lproj"),
                .copy("../../Resources/ml.lproj")
            ]
        ),
        .testTarget(
            name: "SlotnrTests",
            dependencies: ["Slotnr"],
            path: "Tests/SlotnrTests"
        )
    ]
)
