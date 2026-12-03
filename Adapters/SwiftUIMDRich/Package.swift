// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Deliberately separate manifest: both packages require Swift tools 6.4.
// The portable root never resolves or links either Apple-only WebKit provider.
let package = Package(
    name: "SwiftUIMDRich",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [
        .library(name: "SwiftUIMDRich", targets: ["SwiftUIMDRich"]),
        .executable(name: "SwiftUIMDRichSpecimen", targets: ["SwiftUIMDRichSpecimen"]),
    ],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-KaTeX.git", .upToNextMinor(from: "0.2.1")),
        .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", .upToNextMinor(from: "0.1.5")),
    ],
    targets: [
        .target(name: "SwiftUIMDRich", dependencies: [
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "KaTeX", package: "Swift-KaTeX"),
            .product(name: "Mermaid", package: "Swift-Mermaid"),
        ]),
        .executableTarget(name: "SwiftUIMDRichSpecimen", dependencies: ["SwiftUIMDRich",
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD")]),
        .testTarget(name: "SwiftUIMDRichTests", dependencies: [
            "SwiftUIMDRich", .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
