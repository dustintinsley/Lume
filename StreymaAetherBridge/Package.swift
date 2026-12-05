// swift-tools-version: 6.2
import PackageDescription

/// A dynamic library so AetherEngine and its AetherLib* frameworks link into an
/// image of their own, apart from KSPlayer's Libav* frameworks in Streyma's.
/// Library evolution keeps the Aether C modules out of Streyma's compile; SwiftPM
/// accepts the unsafe flag because Streyma consumes this package by path.
let package = Package(
    name: "StreymaAetherBridge",
    platforms: [
        .iOS(.v18),
        .tvOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "StreymaAetherBridge", type: .dynamic, targets: ["StreymaAetherBridge"])
    ],
    dependencies: [
        .package(url: "https://github.com/superuser404notfound/AetherEngine", exact: "7.75.0")
    ],
    targets: [
        .target(
            name: "StreymaAetherBridge",
            dependencies: [
                .product(name: "AetherEngine", package: "AetherEngine")
            ],
            swiftSettings: [
                .unsafeFlags(["-enable-library-evolution"]),
                .defaultIsolation(MainActor.self)
            ]
        )
    ]
)
