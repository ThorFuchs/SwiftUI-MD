// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// NR07C: optional nested Swift Math Engine provider.
// - Temporary owner exception to the NR01 published-version rule: the engine has
//   no release yet, so this adapter pins the exact owner-approved revision.
//   Replace it with a compatible release range before any SwiftUI-MD release.
// - The engine declares macOS 27.0 only, so this adapter does too. The root package
//   and its macOS 15 / iOS 18 floors are unchanged, and the root never resolves
//   or links the engine.
let package = Package(
    name: "SwiftUIMDMath",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "SwiftUIMDMath", targets: ["SwiftUIMDMath"]),
    ],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Math-Engine.git",
                 revision: "2af331d4d36fa7c80f202a95d049267c105b20c6"),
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
