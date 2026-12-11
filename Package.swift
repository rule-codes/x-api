// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "x-api",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "X API", targets: ["X API"])
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/x", branch: "main", traits: ["HTTPClient"])
    ],
    targets: [
        .target(
            name: "X API",
            dependencies: [
                .product(name: "X", package: "x"),
                .product(name: "X HTTP Client", package: "x"),
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
