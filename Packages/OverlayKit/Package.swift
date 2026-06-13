// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OverlayKit",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "OverlayKit", targets: ["OverlayKit"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
    ],
    targets: [
        .target(name: "OverlayKit", dependencies: ["Catalog"]),
        .testTarget(name: "OverlayKitTests", dependencies: ["OverlayKit", "Catalog"]),
    ]
)
