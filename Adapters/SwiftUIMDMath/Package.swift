// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// NR07C/NR10.4: optional nested Swift Math Engine provider.
// - The engine's first release (0.1.0) ended the temporary NR01 revision
//   exception. Pre-1.0, the adapter admits the minor-compatible 0.1.x range;
//   CI retains the exact resolved release, tag and checkout.
// - The engine declares macOS 15 / iOS 18, the same floors as the root. The
//   root never resolves or links the engine.
let package = Package(
    name: "SwiftUIMDMath",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SwiftUIMDMath", targets: ["SwiftUIMDMath"]),
    ],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Math-Engine.git",
                 .upToNextMinor(from: "0.1.0")),
    ],
    targets: [
        .target(name: "SwiftUIMDMath", dependencies: [
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftMathNative", package: "Swift-Math-Engine"),
        ]),
        .testTarget(name: "SwiftUIMDMathTests", dependencies: [
            "SwiftUIMDMath", .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
