# SwiftUIMDHighlight

Optional local portable SwiftPM adapter, Swift tools 6.4. It depends on the
root SwiftUIMDCore and Swift-Highlight 1.1.0 (exact revision
`50b0dcf73cb8c27d0d402f52efa1e294cc3d50ee`). No SwiftUI, WebKit,
HTML renderer, code-card or execution dependency. The root manifest and
the existing SwiftUIMDRich dependency graph remain unchanged.

```swift
import SwiftUIMDCore
import SwiftUIMDHighlight

let document = try MarkdownPreparer().prepare(source)
let display = PreparedDisplayDocument(document)
let analyzer = CodeHighlightPreparation()
let highlights = try await analyzer.prepare(display)
```

Use the same prepared code block and occurrence ID when looking up results.
Only explicit single-language fences are admitted; rich math/Mermaid
fences, ambiguous info strings, indented code and unsupported languages
remain literal. Analysis is whole-block; scope data contains no HTML or
appearance. There is no hard regex deadline.

Run `swift test --package-path Adapters/SwiftUIMDHighlight` from a fresh
exact checkout. Verify the Swift-Highlight and SwiftGFM dependency checkout
HEADs as well as Package.resolved. Native rendering is the next slice.
