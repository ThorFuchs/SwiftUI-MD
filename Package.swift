// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

var products: [Product] = [
    .library(name: "SwiftUIMDCore", targets: ["SwiftUIMDCore"]),
]
var targets: [Target] = [
    .target(
        name: "SwiftUIMDCore",
        dependencies: [.product(name: "SwiftGFM", package: "Swift-GFM")]
    ),
    .testTarget(
        name: "SwiftUIMDCoreTests",
        dependencies: ["SwiftUIMDCore", .product(name: "SwiftGFM", package: "Swift-GFM")]
    ),
]

// SwiftPM resolves the manifest on the host. Apple SDK consumers use the
// native product; Linux can build/test the entire portable core independently.
#if os(macOS)
products += [
    .library(name: "SwiftUIMD", targets: ["SwiftUIMD"]),
    .executable(name: "SwiftUIMDSpecimen", targets: ["SwiftUIMDSpecimen"]),
]
targets += [
    .target(name: "SwiftUIMD", dependencies: ["SwiftUIMDCore", .product(name: "SwiftGFM", package: "Swift-GFM")]),
    .executableTarget(name: "SwiftUIMDSpecimen", dependencies: ["SwiftUIMD", "SwiftUIMDCore"]),
    .testTarget(name: "SwiftUIMDTests", dependencies: ["SwiftUIMD", "SwiftUIMDCore"]),
]
#endif

let package = Package(
    name: "SwiftUI-MD",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: products,
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-GFM.git", revision: "a0bb812c82225fe2e2d08c3bc2927e1b9f8f7d9b"),
    ],
    targets: targets,
    swiftLanguageModes: [.v6]
)
