# Toolchain and deployment policy

Owner decision, NR07A follow-up: use Swift tools 6.4 or later for SwiftUI-MD, independently of the minimum operating system on which compiled consumers run. Keep Swift 6 language mode (`.v6`). Do not infer a minimum OS from the host Xcode or Swift version. Do not automatically raise deployment targets when updating toolchains. This records the current repository decision and the portfolio direction; it does not modify other repositories.

| Component | Tools | Declared Apple minimum | Qualification status |
| --- | --- | --- | --- |
| Root package (Core + SwiftUIMD) | 6.4+ | macOS 15 / iOS 18 | NR07A build pending; root package has shared deployment minima even for its portable product |
| SwiftUIMDRich local adapter | 6.4+ | macOS 15 / iOS 18 | NR07A adapter build pending |
| Swift-KaTeX 0.2.1 | 6.4+ | macOS 14 / iOS 17 / visionOS 1 | upstream manifest; consumer integration pending |
| Swift-Mermaid 0.1.5 | 6.4+ | macOS 14 / iOS 17 / visionOS 1 | upstream manifest; consumer integration pending |
| SwiftGFM 1.1.0 | 6.0+ | no explicit platform override in manifest | unchanged exact dependency |
| Swift-Math-Engine current main | 6.4+ | macOS 27 | not a dependency; future provider admission must not silently raise root floors |

The native renderer uses SwiftUI TextRenderer and custom TextAttribute (introduced with iOS 18 / macOS 15, see [WWDC24](https://developer.apple.com/videos/play/wwdc2024/10151/?time=743)). Preserve those floors rather than add a second implementation to support earlier systems. Core itself has no SwiftUI dependency; its independently lower Apple floor has not been established and SwiftPM applies the root package's platform declarations to its products. Linux remains portable Core only. Other Apple platforms are not admitted by this change.

Retain the optional nested rich adapter to isolate WebKit and Apple-only dependencies, not to accommodate an older compiler. No provider repin or integration into unrelated repositories. Do not import the future math engine into root if its platform contract is higher.

## Qualification gates

- Exact root and adapter manifests: Swift tools 6.4; macOS 15 and iOS 18 unchanged; Swift language mode 6.
- Actual toolchain version receipt; CI refuses Swift below 6.4 with an explicit HOLD diagnostic. Hosted runner label is not a guarantee of toolchain availability. Do not claim a toolchain failure is a product test failure. Existing runner selection unchanged pending available compatible runner.
- Fresh macOS checkout: exact pins, root 74 and adapter 4 test methods, both specimens built; archive source/identity, logs and native artifacts. Linux root 41 methods on Swift 6.4+ remains separate.
- Build both library products for generic iOS Simulator with an installed compatible SDK and no deployment-target override. Inspect effective settings for iOS 18. A successful build checks SDK/API compatibility, not runtime behavior.
- Release acceptance requires actual runtime evidence on the declared minimum OS versions (macOS 15 and iOS/iPadOS 18), including attachment baseline and rich provider rendering. Newer macOS/Xcode tests alone do not prove the runtime floor; simulator SDK compilation alone does not prove an iOS runtime. Record unsupported/untested platforms honestly.
