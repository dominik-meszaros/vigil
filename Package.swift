// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Vigil",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Vigil", targets: ["Vigil"])],
    targets: [
        .executableTarget(name: "Vigil"),
    ]
)
