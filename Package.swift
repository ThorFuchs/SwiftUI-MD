// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "SwiftUI-MD",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SwiftUIMDCore", targets: ["SwiftUIMDCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-GFM.git", exact: "1.1.0"),
    ],
    targets: [
        .target(
            name: "SwiftUIMDCore",
            dependencies: [.product(name: "SwiftGFM", package: "Swift-GFM")]
        ),
        .testTarget(
            name: "SwiftUIMDCoreTests",
            dependencies: ["SwiftUIMDCore", .product(name: "SwiftGFM", package: "Swift-GFM")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
