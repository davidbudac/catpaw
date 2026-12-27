// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CatPaw",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "CatPaw", path: "Sources/CatPaw", resources: [.copy("Pictures")]),
        .testTarget(name: "CatPawTests", dependencies: ["CatPaw"], path: "Tests/CatPawTests"),
    ]
)
