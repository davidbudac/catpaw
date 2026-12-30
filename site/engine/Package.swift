// swift-tools-version:6.0
import PackageDescription

// The app's own Motion and Art, built for the browser. `build.sh` copies them
// into Sources/Engine/App and points their imports at `Shim`.
let package = Package(
    name: "CatEngine",
    targets: [
        .target(name: "Polygons", cxxSettings: [.headerSearchPath("."), .unsafeFlags(["-Oz", "-fno-exceptions", "-fno-rtti"])]),
        .target(name: "Shim", dependencies: ["Polygons"], swiftSettings: [.unsafeFlags(["-Ounchecked", "-wmo"])]),
        .executableTarget(name: "Engine", dependencies: ["Shim"],
                          swiftSettings: [.unsafeFlags(["-Osize", "-wmo", "-Xclang-linker", "-mexec-model=reactor"])],
                          linkerSettings: [.unsafeFlags(["-Xclang-linker", "-mexec-model=reactor", "-Xlinker", "--gc-sections", "-Xlinker", "--strip-all"])]),
    ],
    swiftLanguageModes: [.v5],
    cxxLanguageStandard: .cxx17
)
