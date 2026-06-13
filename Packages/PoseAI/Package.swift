// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PoseAI",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "PoseAI", targets: ["PoseAI"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
    ],
    targets: [
        .target(name: "PoseAI", dependencies: ["Catalog"]),
        .testTarget(name: "PoseAITests", dependencies: ["PoseAI"]),
    ]
)
