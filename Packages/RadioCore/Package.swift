// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RadioCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RadioCore", targets: ["RadioCore"])],
    targets: [
        .target(name: "RadioCore"),
        .testTarget(name: "RadioCoreTests", dependencies: ["RadioCore"], resources: [.copy("Fixtures")]),
    ]
)
