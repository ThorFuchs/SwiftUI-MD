// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Qualification-only: exact ViewMarkdown donor sources resolve the canonical
// default Markdown style. The production packages never link this graph; they
// embed only the generated resolved wire bytes (Scripts/generate-nr09b7-canonical-default.py).
let package = Package(
    name: "SwiftUIMDCanonicalDefaultQualification",
    platforms: [.macOS(.v15), .iOS(.v18)],
    targets: [
        .target(name: "ViewMarkdownPublication"),
        .executableTarget(name: "CanonicalDefaultDonor", dependencies: ["ViewMarkdownPublication"]),
    ],
    swiftLanguageModes: [.v6]
)
