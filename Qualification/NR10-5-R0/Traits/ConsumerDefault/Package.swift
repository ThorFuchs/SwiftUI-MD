// swift-tools-version: 6.4
// SPDX-License-Identifier: Apache-2.0
import PackageDescription

let package = Package(
    name: "ConsumerDefault",
    platforms: [.macOS(.v15), .iOS(.v18)],
    dependencies: [.package(path: "../Provider")],
    targets: [.executableTarget(name: "ConsumerDefault",
        dependencies: [.product(name: "TraitProbe", package: "Provider")])],
    swiftLanguageModes: [.v6]
)
