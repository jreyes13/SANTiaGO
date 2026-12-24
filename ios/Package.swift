// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SANTiaGO",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "SANTiaGOCore",
            targets: ["SANTiaGOCore"]
        )
    ],
    dependencies: [
        // Meta Wearables Device Access Toolkit (activar al compilar en Xcode con acceso al repo de Meta):
        // .package(url: "https://github.com/meta/meta-wearables-dat-ios", from: "1.0.0")
    ],
    targets: [
        .target(
            name: "SANTiaGOCore",
            path: "SANTiaGO/Core"
        )
    ]
)
