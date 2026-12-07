// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PuzzleKit",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "PuzzleCore", targets: ["PuzzleCore"]),
        .executable(name: "packgen", targets: ["packgen"]),
    ],
    targets: [
        .target(name: "PuzzleCore"),
        .executableTarget(name: "packgen", dependencies: ["PuzzleCore"]),
        .testTarget(name: "PuzzleCoreTests", dependencies: ["PuzzleCore"]),
    ]
)
