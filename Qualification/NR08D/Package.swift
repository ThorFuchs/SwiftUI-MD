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
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(name: "SwiftUIMDRich", path: "../../Adapters/SwiftUIMDRich"),
        .package(name: "SwiftUIMDHighlight", path: "../../Adapters/SwiftUIMDHighlight"),
    ],
    targets: [
        .target(name: "SwiftUIMDIntegratedQualification", dependencies: [
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUIMDRich"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUIMDHighlight"),
        ]),
        .executableTarget(name: "SwiftUIMDIntegratedSpecimen", dependencies: [
            "SwiftUIMDIntegratedQualification",
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUIMDRich"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUIMDHighlight"),
        ]),
        .testTarget(name: "SwiftUIMDIntegratedQualificationTests", dependencies: [
            "SwiftUIMDIntegratedQualification",
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDRich", package: "SwiftUIMDRich"),
            .product(name: "SwiftUIMDHighlight", package: "SwiftUIMDHighlight"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
