// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Hotd0gKit",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "Hotd0gKit", targets: ["Hotd0gKit"])
    ],
    targets: [
        .target(
            name: "Hotd0gKit",
            path: "Sources/Hotd0gKit",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("Foundation"),
                .linkedFramework("FileProvider")
            ]
        )
    ]
)
