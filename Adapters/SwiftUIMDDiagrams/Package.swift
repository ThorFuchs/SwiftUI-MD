// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// 0.3.0: test harness. The SwiftUIMDDiagrams library is a product of the
// root package (trait `Diagrams`), which admits Swift-Diagrams 0.4.x (exact
// release, tag, lock and checkout are verified by CI). DocumentStyles
// provides the themes the document-style tests resolve.
let package = Package(
    name: "SwiftUIMDDiagrams",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../..", traits: ["Diagrams"]),
        .package(url: "https://github.com/ThorFuchs/Swift-DocStudio.git", .upToNextMinor(from: "0.8.0")),
    ],
    targets: [
        .testTarget(name: "SwiftUIMDDiagramsTests", dependencies: [
            .product(name: "SwiftUIMDDiagrams", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftUIMDDocumentStyles", package: "SwiftUI-MD"),
            .product(name: "DocumentStyles", package: "Swift-DocStudio"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
