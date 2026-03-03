// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DAWApp",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "DAWApp", targets: ["DAWApp"])
    ],
    targets: [
        .executableTarget(name: "DAWApp"),
        .testTarget(name: "DAWAppTests", dependencies: ["DAWApp"])
    ]
)
