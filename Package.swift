// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Siren",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .tvOS(.v17)],
    products: [.library(name: "Siren", targets: ["Siren"])],
    targets: [
        .target(
            name: "Siren",
            resources: [
                .process("Resources"),
                .copy("PrivacyInfo.xcprivacy")
            ]
        ),
        .testTarget(
            name: "SirenTests",
            dependencies: ["Siren"]
        )
    ],
    swiftLanguageModes: [.v6]
)
