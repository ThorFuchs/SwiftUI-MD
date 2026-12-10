// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// 0.2.0 (P0-8): test and specimen harness. The SwiftUIMDRich library is a
// product of the root package (trait `Rich`), so hosts resolve it by URL;
// this package keeps its tests and specimen.
let package = Package(
    name: "SwiftUIMDRich",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .executable(name: "SwiftUIMDRichSpecimen", targets: ["SwiftUIMDRichSpecimen"]),
    ],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../..", traits: ["Rich"]),
    ],
    targets: [
        .executableTarget(name: "SwiftUIMDRichSpecimen", dependencies: [
            .product(name: "SwiftUIMDRich", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD")]),
        .testTarget(name: "SwiftUIMDRichTests", dependencies: [
            .product(name: "SwiftUIMDRich", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
