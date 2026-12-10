# Toolchain and deployment policy

Use Swift tools 6.4 or later and Swift language mode 6 for all five SwiftUI-MD manifests. The compiler requirement is independent of deployment minima; keep macOS 15 / iOS 18 unless real API requirements justify a reviewed change. Do not raise OS floors merely to align dependency declarations.

## Admitted dependency baseline

| Component | Tools | Declared Apple minima | Exact admission |
| --- | --- | --- | --- |
| Root (Core + Native), Highlight and Rich adapters, NR08D and NR09A qualification packages | 6.4 | macOS 15 / iOS 18 | All five local manifests |
| Swift-GFM | 6.4 | no explicit platform override | `>=1.2.0, <2.0.0`; published 1.2.0 = `56b02dc07cc07f143e4886c38ff521a2299e5dfd` (historical pin `0cbe61eb`) |
| Swift-Highlight | 6.1 | macOS 15 / iOS 18 | 1.1.0 / `50b0dcf73cb8c27d0d402f52efa1e294cc3d50ee` |
| Swift-KaTeX | 6.4 | macOS 14 / iOS 17 / visionOS 1 | 0.2.1 / `0a4b542ae56954bc0ab21c85fe3c3949428cf497` |
| Swift-Mermaid | 6.4 | macOS 14 / iOS 17 / visionOS 1 | 0.1.5 / `7b5d315c8c3232808f190e85b31b1513508cbe9a` |
| Swift-Math-Engine (math adapter only) | 6.4 | macOS 15 / iOS 18 | `>=0.1.0, <0.2.0`; published 0.1.0 = `32c179ba2bb1bc170a362066a35a6a4596feb94c` (historical pin `2af331d`) |

Apart from Swift-Math-Engine, these external manifests introduce no additional SwiftPM dependencies; the engine requires `swift-crypto` from 5.2.0 (linked only on Linux, so not in the Apple adapter build), which the math adapter therefore resolves together with `swift-asn1`. The root resolves only Swift-GFM; the optional adapters admit their respective providers; the integrated graph admits all four. An older tools minimum is compatible with a 6.4 compiler. Lower dependency OS floors are intentional and are not raised. Active manifests use compatible published ranges (NR01.1); CI retains the exact resolved release, tag and checkout. Swift-Math-Engine is not a root dependency: the optional `Adapters/SwiftUIMDMath` admits its 0.1.x releases (pre-1.0 minor-compatible range; NR10.4 ended the temporary revision exception). The engine declares macOS 15 / iOS 18, the same floors as the root; its adapter tests run on actual macOS 15 in the NR10.3 runtime matrix.

The native renderer uses SwiftUI TextRenderer and custom TextAttribute (introduced with iOS 18 / macOS 15, see [WWDC24](https://developer.apple.com/videos/play/wwdc2024/10151/?time=743)). Core itself has no SwiftUI dependency; its independently lower Apple floor is not established, and SwiftPM applies the root platform declarations to its products. Linux remains portable Core only. The optional Rich adapter isolates WebKit from the root. Other Apple platforms are not admitted by this policy.

## Qualification and custody

- [Qualified integration main](https://github.com/ThorFuchs/SwiftUI-MD/actions/runs/46899134839) at `fa392d31e2026071d360df4f4cf931dc0dbf596a` passed both hosted Linux and macOS. The exact producer and dependency-closure verifier checks resolved identities, versions, revisions and clean checkout HEADs. Earlier historical verifiers remain unchanged.
- CI requires Swift 6.4 or later, records the actual checkout and compiler, runs portable and native inventories, adapter and integrated provider tests, specimen builds and retains artifacts.
- The current macOS CI lane must additionally build the integrated library for generic iOS Simulator, without overriding its deployment target. Reuse the NR08D compiler-target verifier to check exact iOS 18 module floors, the lower provider floors, and Swift-GFM compatibility. Verify the actual Xcode dependency checkout revisions against the existing admitted graph.
- This SDK build is not minimum-OS runtime qualification. Newer hosted macOS tests and generic simulator builds do not prove minimum-OS runtime behavior.
- NR10.3 runtime matrix (`.github/workflows/runtime-matrix.yml`, see [NR10.3](NR10-3-RUNTIME-MATRIX.md)): every pull request runs the root Core and native test suites, built with the swift.org Swift 6.4.3 toolchain for the floor targets, on actual macOS 15 (all 220 tests) and on an iOS 18.6 simulator runtime (121 Core and the 18 native tests that compile for iOS). Exact inventories are verified from structured results. Still open for release acceptance: rich rendering and attachment layout on the minimum OS (optional adapters), iOS pixel comparison, iPadOS and physical devices.
- Do not interpret a runner/toolchain failure as a product failure. No tag or release is implied by mainline qualification.
