// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

// Fails to compile off Apple platforms on purpose (imports Darwin).
let package = Package(
    name: "AppleOnlyEngine",
    platforms: [.macOS(.v15), .iOS(.v18)],
    products: [.library(name: "AppleOnlyEngine", targets: ["AppleOnlyEngine"])],
    targets: [.target(name: "AppleOnlyEngine")],
    swiftLanguageModes: [.v6]
)
