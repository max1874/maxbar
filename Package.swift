// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "mira",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Mira", targets: ["Mira"])
    ],
    targets: [
        .executableTarget(name: "Mira")
    ],
    swiftLanguageModes: [.v5]
)
