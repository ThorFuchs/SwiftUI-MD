// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Optional portable analysis adapter. The root package does not resolve or
// link the highlighter, and this adapter does not depend on WebKit or SwiftUI.
let package = Package(
    name: "SwiftUIMDHighlight",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "SwiftUIMDHighlight", targets: ["SwiftUIMDHighlight"])],
    dependencies: [
        .package(name: "SwiftUI-MD", path: "../.."),
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", exact: "1.1.0"),
    ],
    targets: [
        .target(name: "SwiftUIMDHighlight", dependencies: [
            .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
            .product(name: "SwiftHighlight", package: "Swift-Highlight"),
        ]),
        .testTarget(name: "SwiftUIMDHighlightTests", dependencies: [
            "SwiftUIMDHighlight", .product(name: "SwiftUIMDCore", package: "SwiftUI-MD"),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
