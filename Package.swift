// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "auth0-JWTDecode.swift",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "JWTDecode", targets: ["JWTDecode"])
    ],
    dependencies: [
        .package(url: "https://github.com/Quick/Quick.git", .upToNextMajor(from: "7.0.0")),
        .package(url: "https://github.com/Quick/Nimble.git", .upToNextMajor(from: "12.0.0")),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4648", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
    ],
    targets: [
        .target(
            name: "JWTDecode",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "IETF RFC 4648", package: "ietf-rfc-4648"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
            ]
        ),
        .testTarget(
            name: "JWTDecode.swiftTests",
            dependencies: [
                .target(name: "JWTDecode"),
                .product(name: "Quick", package: "Quick"),
                .product(name: "Nimble", package: "Nimble"),
            ],
            path: "JWTDecodeTests",
            exclude: ["Info.plist", "JWTDecode-visionOS.xctestplan"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "JWTDecode Fork Tests",
            dependencies: [
                .target(name: "JWTDecode")
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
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
