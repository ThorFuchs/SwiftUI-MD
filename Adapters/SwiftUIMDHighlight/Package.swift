// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Optional portable analysis adapter. The root package does not resolve or
// link the highlighter. The portable library does not depend on WebKit or SwiftUI.
var products: [Product] = [.library(name: "SwiftUIMDHighlight", targets: ["SwiftUIMDHighlight"])]
var targets: [Target] = [
    .target(name: "SwiftUIMDHighlight", dependencies: [
        .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
        .product(name: "SwiftHighlight", package: "Swift-Highlight"),
    ]),
    .testTarget(name: "SwiftUIMDHighlightTests", dependencies: [
        "SwiftUIMDHighlight", .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
    ]),
]

#if os(macOS)
products.append(.executable(name: "SwiftUIMDHighlightSpecimen", targets: ["SwiftUIMDHighlightSpecimen"]))
targets += [
    .executableTarget(name: "SwiftUIMDHighlightSpecimen", dependencies: [
        "SwiftUIMDHighlight", .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
    ]),
    .testTarget(name: "SwiftUIMDHighlightNativeTests", dependencies: [
        "SwiftUIMDHighlight", .product(name: "SwiftUIMD", package: "SwiftUI-MD"),
        .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
    ]),
]
#endif

let package = Package(
    name: "SwiftUIMDHighlight",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: products,
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", exact: "1.1.0"),
    ],
    targets: targets,
    swiftLanguageModes: [.v6]
)
