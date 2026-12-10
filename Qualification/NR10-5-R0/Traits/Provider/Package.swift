// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// NR10.5 R0: stands in for the root package with trait-guarded engines.
// - Highlighting: a remote, portable engine dependency (Swift-Highlight).
// - AppleEngine: a local engine that cannot compile off Apple platforms,
//   guarded by trait and platform together.
let package = Package(
    name: "TraitProbeProvider",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "TraitProbe", targets: ["TraitProbe"])],
    traits: [
        .default(enabledTraits: ["Highlighting", "AppleEngine"]),
        .trait(name: "Highlighting", description: "Code highlighting engine"),
        .trait(name: "AppleEngine", description: "Apple-only artwork engine"),
    ],
    dependencies: [
        .package(url: "https://github.com/ThorFuchs/Swift-Highlight.git", from: "1.1.0"),
        .package(path: "../AppleOnlyEngine"),
    ],
    targets: [
        .target(name: "TraitProbe", dependencies: [
            .product(name: "SwiftHighlight", package: "Swift-Highlight",
                     condition: .when(traits: ["Highlighting"])),
            .product(name: "AppleOnlyEngine", package: "AppleOnlyEngine",
                     condition: .when(platforms: [.macOS, .iOS], traits: ["AppleEngine"])),
        ]),
    ],
    swiftLanguageModes: [.v6]
)
