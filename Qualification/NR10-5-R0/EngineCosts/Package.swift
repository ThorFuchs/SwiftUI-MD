// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// NR10.5 R0: measurement only. Start and render costs of the existing
// engines (Swift Math Engine, KaTeX, Mermaid) through their adapters.
let package = Package(
    name: "NR105EngineCosts",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../../.."),
        .package(name: "SwiftUIMDMath", path: "../../../Adapters/SwiftUIMDMath"),
        .package(name: "SwiftUIMDRich", path: "../../../Adapters/SwiftUIMDRich"),
    ],
    targets: [
        .testTarget(name: "EngineCostTests", dependencies: [
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDMath", package: "SwiftUIMDMath"),
            .product(name: "SwiftUIMDRich", package: "SwiftUIMDRich"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
