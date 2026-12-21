// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RootwalkCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RootwalkCore", targets: ["RootwalkCore"])],
    targets: [
        .target(name: "RootwalkCore"),
        .testTarget(name: "RootwalkCoreTests", dependencies: ["RootwalkCore"]),
    ]
)
