// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CatPaw",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "CatPaw",
            path: "Sources/CatPaw"
        )
    ]
)
