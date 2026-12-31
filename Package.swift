// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CatPaw",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "CatPaw", path: "Sources/CatPaw", exclude: ["Fonts/BagelFatOne-LICENSE.txt", "Fonts/ZenMaruGothic-LICENSE.txt"],
            // Inside the program itself, so that it finds them wherever it is started from.
            resources: ["BagelFatOne-Regular", "ZenMaruGothic-Medium", "ZenMaruGothic-Bold"].map { .embedInCode("Fonts/\($0).ttf") }),
        .testTarget(name: "CatPawTests", dependencies: ["CatPaw"], path: "Tests/CatPawTests"),
    ]
)
