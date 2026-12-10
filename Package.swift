// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// 0.2.0 (P0-8, NR10.5 packaging A): the optional engine adapters are
// products of this package, each behind a package trait that is on by
// default. A host that depends on SwiftUI-MD by URL gets every product;
// `traits: []` (or a subset) removes an engine's code and its dependency,
// which SwiftPM then does not even fetch. The visible renderer and the
// semantic IR stay WebKit/HTML-free: only SwiftUIMDRich (trait `Rich`)
// uses the offscreen WebKit producers of Swift-KaTeX and Swift-Mermaid.
var products: [Product] = [
    .library(name: "SwiftUIMDCore", targets: ["SwiftUIMDCore"]),
    .library(name: "SwiftUIMDHighlight", targets: ["SwiftUIMDHighlight"]),
]
var dependencies: [Package.Dependency] = [
    .package(url: "https://github.com/ThorFuchs/Swift-GFM.git", from: "1.3.0"),
    .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.1.0"),
]
var targets: [Target] = [
    .target(
        name: "SwiftUIMDCore",
        dependencies: [.product(name: "SwiftGFM", package: "Swift-GFM")]
    ),
    .testTarget(
        name: "SwiftUIMDCoreTests",
        dependencies: ["SwiftUIMDCore", .product(name: "SwiftGFM", package: "Swift-GFM")]
    ),
    // Portable: typed code fences analysed by Swift-Highlight.
    .target(name: "SwiftUIMDHighlight", dependencies: [
        "SwiftUIMDCore",
        .product(name: "SwiftHighlight", package: "Swift-Highlight", condition: .when(traits: ["Highlighting"])),
    ]),
]

// SwiftPM resolves the manifest on the host. Apple SDK consumers use the
// native products; Linux can build/test the entire portable core independently.
#if os(macOS)
products += [
    .library(name: "SwiftUIMD", targets: ["SwiftUIMD"]),
    .library(name: "SwiftUIMDRich", targets: ["SwiftUIMDRich"]),
    .library(name: "SwiftUIMDMath", targets: ["SwiftUIMDMath"]),
    .executable(name: "SwiftUIMDSpecimen", targets: ["SwiftUIMDSpecimen"]),
]
dependencies += [
    // Pre-1.0 producers: minor-compatible ranges (NR01).
    .package(url: "https://github.com/ThorFuchs/Swift-KaTeX.git", .upToNextMinor(from: "0.2.1")),
    .package(url: "https://github.com/ThorFuchs/Swift-Mermaid.git", .upToNextMinor(from: "0.1.5")),
    .package(url: "https://github.com/ThorFuchs/Swift-Math-Engine.git", .upToNextMinor(from: "0.1.0")),
]
targets += [
    .target(name: "SwiftUIMD", dependencies: ["SwiftUIMDCore", .product(name: "SwiftGFM", package: "Swift-GFM")]),
    // KaTeX math and Mermaid diagrams through offscreen WebKit producers.
    .target(name: "SwiftUIMDRich", dependencies: [
        "SwiftUIMD", "SwiftUIMDCore",
        .product(name: "KaTeX", package: "Swift-KaTeX", condition: .when(traits: ["Rich"])),
        .product(name: "Mermaid", package: "Swift-Mermaid", condition: .when(traits: ["Rich"])),
    ]),
    // Native math artwork with Swift Math Engine.
    .target(name: "SwiftUIMDMath", dependencies: [
        "SwiftUIMD", "SwiftUIMDCore",
        .product(name: "SwiftMathNative", package: "Swift-Math-Engine", condition: .when(traits: ["Math"])),
    ]),
    .executableTarget(name: "SwiftUIMDSpecimen", dependencies: ["SwiftUIMD", "SwiftUIMDCore"]),
    .testTarget(name: "SwiftUIMDTests", dependencies: ["SwiftUIMD", "SwiftUIMDCore"]),
]
#endif

let package = Package(
    name: "SwiftUI-MD",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: products,
    traits: [
        .default(enabledTraits: ["Rich", "Math", "Highlighting"]),
        .trait(name: "Rich", description: "SwiftUIMDRich: KaTeX math and Mermaid diagram artwork (offscreen WebKit producers)."),
        .trait(name: "Math", description: "SwiftUIMDMath: native math artwork with Swift Math Engine."),
        .trait(name: "Highlighting", description: "SwiftUIMDHighlight: code highlighting with Swift-Highlight."),
    ],
    dependencies: dependencies,
    targets: targets,
    swiftLanguageModes: [.v6]
)
