// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlutocracyCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "PlutocracyCore", targets: ["PlutocracyCore"]),
    ],
    dependencies: [
        .package(path: "../MVEEngine"),
    ],
    targets: [
        .target(name: "PlutocracyCore", dependencies: [.product(name: "MVEEngine", package: "MVEEngine")]),
        .testTarget(name: "PlutocracyCoreTests", dependencies: ["PlutocracyCore"],
                    swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
