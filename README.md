# SwiftUI-MD

A document-oriented, native SwiftUI Markdown rendering package. GFM semantics are owned by SwiftGFM; rendering is a derived, immutable projection. No WebView, HTML DOM, editor state, document mutation or custom rendered-text selection engine.

**Status:** NR04 native compound block candidate on the qualified NR03 foundation. Nested quotes, lists, read-only tasks and GFM tables now have native views. Not a release.

## Portable preparation

```swift
import SwiftUIMDCore

let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
```

Consumers can also prepare an existing SwiftGFM parse through `prepare(parsed:)`. The whole document supplies context. Raw source is retained; backend source positions are not editable byte ranges.

## Native document presentation (Apple platforms)

```swift
import SwiftUIMD
import SwiftUIMDCore

// Prepare once, outside SwiftUI body, on the main actor.
let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
let presentation = NativeMarkdownRenderer.prepare(document, style: .editorial)
// In a SwiftUI view:
MarkdownView(document: presentation)
```

The host owns outer paper/padding and scroll. Reprepare on changed source revision or explicit style. Standalone consumers can use `BlockDisplayProjection`, `NativeMarkdownRenderer.prepare(projection, style:)`, and `MarkdownBlockView(block:)`. `MarkdownInlineView` remains available. Links/images remain inert. Raw markup and unsupported blocks get visible fallback. Tables use native SwiftUI Grid, with horizontal scrolling when the intrinsic grid does not fit. List markers share a native Grid column. No rich fence execution or renderer-owned document selection.

On macOS:
```sh
swift run SwiftUIMDSpecimen
```

- [Architecture and scope](Docs/NR00-ARCHITECTURE.md)
- [AST-to-IR contract](Docs/NR01-SEMANTIC-CONTRACT.md)
- [Native inline contract](Docs/NR02-NATIVE-INLINE-TEXT.md)
- [Standard block contract](Docs/NR03-NATIVE-BLOCK-RENDERING.md)
- [Compound block contract](Docs/NR04-NATIVE-COMPOUND-BLOCKS.md)
- [Wave plan](Docs/ROADMAP.md)

Swift 6.0+; SwiftGFM pinned exactly to 1.1.0. Run `swift test` with GitHub dependency access. Linux qualifies portable tests; macOS additionally builds/tests native views and the specimen. Other Apple platform qualification remains open. Apache-2.0. Textual 0.5.0 is an architectural reference only, not a dependency or source donor.
