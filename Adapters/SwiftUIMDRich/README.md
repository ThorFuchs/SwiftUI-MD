# SwiftUIMDRich — transitional rich artwork

Opt-in local SwiftPM adapter in the SwiftUI-MD checkout. Requires Swift 6.4 and an Apple SDK/WebKit content process. Root package also requires Swift tools 6.4+, but retains no KaTeX, Mermaid or WebKit dependency. Both packages declare macOS 15/iOS 18 deployment floors; runtime minimum-OS qualification is open.

Exact releases: Swift-KaTeX 0.2.1 (KaTeX 0.19.1), Swift-Mermaid 0.1.5 (Mermaid 12.3.0). Both use local offscreen WebKit hosts. The actual document uses native SwiftUI Text, Grid and Canvas, not visible WebViews. PDF artifacts are prepared asynchronously outside body. Bundled packages' local-resource/content-rule/trust policies apply; not a general sandbox or hard resource guarantee.

```swift
import SwiftUI
import SwiftUIMD
import SwiftUIMDRich

@MainActor
struct Reader: View {
    let source: String
    @State private var provider = LegacyRichProvider()

    var body: some View {
        ScrollView {
            NativeRichMarkdownView(markdown: source, provider: provider)
        }
    }
}
```

Actual AST fences with exact trimmed info `math` or `mermaid` activate a provider. Pending, failed and over-budget fences retain literal code. The NR07B.2 opt-in rich document view also recognizes typed single-dollar inline and double-dollar display math, using SwiftGFM's shared recognition profile. Ordinary parsing defaults to disabled. Typed math failures retain delimited fallback; no math in tables/code/image descriptions. No silent second parse. No image resource fetching.

From the repository root on macOS with Swift 6.4:
```bash
swift test
swift test --package-path Adapters/SwiftUIMDRich
swift run --package-path Adapters/SwiftUIMDRich SwiftUIMDRichSpecimen
```

This nested package is for local development/qualification, not direct remote subdirectory installation by URL. Final packaging follows release review.

## NR08C media specimen

The existing specimen now generates one host-owned PNG in memory, explicitly admits it in a catalog for the current source, and offers Images and Natural diagrams toggles. An unadmitted remote-looking image remains literal, without a fetch. Native mathematical attachments and the existing PDF provider remain unchanged. Natural diagram width is a layout preference, not a producer input.
