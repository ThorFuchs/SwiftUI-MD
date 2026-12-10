// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "ConsumerHighlight",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [.package(path: "../Provider", traits: ["Highlighting"])],
    targets: [.executableTarget(name: "ConsumerHighlight",
        dependencies: [.product(name: "TraitProbe", package: "Provider")])],
    swiftLanguageModes: [.v6]
)
