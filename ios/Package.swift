// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SANTiaGO",
    platforms: [
        .iOS("17.2")
    ],
    products: [
        .library(
            name: "SANTiaGOCore",
            targets: ["SANTiaGOCore"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/meta/meta-wearables-dat-ios", from: "1.0.0")
    ],
    targets: [
        .target(
            name: "SANTiaGOCore",
            dependencies: [
                .product(name: "MWDATCore", package: "meta-wearables-dat-ios"),
                .product(name: "MWDATCamera", package: "meta-wearables-dat-ios")
            ],
            path: "SANTiaGO/Core"
        )
    ]
)
