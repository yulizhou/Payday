// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Payday",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Payday", targets: ["Payday"])],
    targets: [
        .target(name: "PaydayCore"),
        .executableTarget(name: "Payday", dependencies: ["PaydayCore"]),
        .testTarget(name: "PaydayCoreTests", dependencies: ["PaydayCore"]),
        .testTarget(name: "PaydayAppTests", dependencies: ["Payday", "PaydayCore"])
    ]
)
