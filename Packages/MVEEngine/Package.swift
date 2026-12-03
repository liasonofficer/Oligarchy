// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MVEEngine",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "MVEEngine", targets: ["MVEEngine"]),
    ],
    targets: [
        .target(name: "MVEEngine"),
        .testTarget(name: "MVEEngineTests", dependencies: ["MVEEngine"]),
    ]
)
