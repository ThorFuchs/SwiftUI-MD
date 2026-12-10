// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Qualification-only Apple consumer. Both optional provider adapters are
// consumed together here; no change to their public dependency closures.
let package = Package(
    name: "SwiftUIMDIntegratedQualification",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SwiftUIMDIntegratedQualification", targets: ["SwiftUIMDIntegratedQualification"]),
        .executable(name: "SwiftUIMDIntegratedSpecimen", targets: ["SwiftUIMDIntegratedSpecimen"]),
    ],
    dependencies: [
        // 0.2.0 (P0-8): the adapters are trait-guarded root products.
        .package(name: "SwiftUI-MD", path: "../..", traits: ["Rich", "Highlighting"]),
    ],
    targets: [
        .target(name: "SwiftUIMDIntegratedQualification", dependencies: [
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUI-MD"),
        ]),
        .executableTarget(name: "SwiftUIMDIntegratedSpecimen", dependencies: [
            "SwiftUIMDIntegratedQualification",
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUI-MD"),
        ]),
        .testTarget(name: "SwiftUIMDIntegratedQualificationTests", dependencies: [
            "SwiftUIMDIntegratedQualification",
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUI-MD"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
