// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "LensRay",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LensRayCore", targets: ["LensRayCore"]),
        .executable(name: "LensRayApp", targets: ["LensRayApp"]),
    ],
    targets: [
        .target(name: "LensRayCore"),
        .executableTarget(name: "LensRayApp", dependencies: ["LensRayCore"]),
        .testTarget(name: "LensRayCoreTests", dependencies: ["LensRayCore"]),
    ]
)
