// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CameraKit",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "CameraKit", targets: ["CameraKit"]),
    ],
    dependencies: [
        .package(path: "../Catalog"),
    ],
    targets: [
        .target(name: "CameraKit", dependencies: ["Catalog"]),
        .testTarget(name: "CameraKitTests", dependencies: ["CameraKit"]),
    ]
)
