// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Injectra",
    platforms: [.iOS("17.5"), .macOS(.v15)],
    products: [
        .library(name: "Injectra", targets: ["Injectra"])
    ],
    targets: [
        .target(name: "Injectra", path: "Injectra"),
        .testTarget(name: "InjectraTests", dependencies: ["Injectra"])
    ]
)
