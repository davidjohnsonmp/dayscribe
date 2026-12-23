// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DayScribe",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "DayScribe", targets: ["DayScribe"])],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", from: "1.2.0")
    ],
    targets: [
        .executableTarget(
            name: "DayScribe",
            dependencies: [.product(name: "WhisperKit", package: "argmax-oss-swift")],
            path: "Sources/DayScribe"
        ),
        .testTarget(
            name: "DayScribeTests",
            dependencies: ["DayScribe"],
            path: "Tests/DayScribeTests"
        )
    ]
)
