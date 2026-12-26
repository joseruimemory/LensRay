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
        // References/: the reference PNGs of RenderReferenceTests, read by path.
        .testTarget(name: "LensRayCoreTests", dependencies: ["LensRayCore"], exclude: ["References"]),
        // The window app, rendered offscreen for the contact sheets, tested through the executable target.
        .testTarget(name: "LensRayAppTests", dependencies: ["LensRayApp"]),
    ]
)
