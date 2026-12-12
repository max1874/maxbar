// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "maxbar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MaxBar", targets: ["MaxBar"])
    ],
    targets: [
        .executableTarget(name: "MaxBar")
    ],
    swiftLanguageModes: [.v5]
)
