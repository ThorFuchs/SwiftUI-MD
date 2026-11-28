# SwiftUI-MD

A document-oriented, native SwiftUI Markdown rendering package. GFM semantics are owned by SwiftGFM; rendering is a derived, immutable projection. No WebView, HTML DOM, editor state, document mutation or custom rendered-text selection engine.

**Status:** NR02 native inline rendering candidate, stacked on the qualified NR01 core. Native block dispatch, attachments, rich content and full semantic styles follow separate waves. Not a release.

## Portable preparation

```swift
import SwiftUIMDCore

let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
```

Consumers can also prepare an existing SwiftGFM parse through `prepare(parsed:)`. The whole document supplies context. Raw source is retained; backend source positions are not editable byte ranges.

## Native inline presentation (Apple platforms)

```swift
import SwiftUIMD
import SwiftUIMDCore

// Given a prepared paragraph's inline runs and the actual document profile:
let projection = InlineTextProjection(runs, configuration: document.configuration)
let content = NativeInlineTextRenderer.prepare(projection)
// In SwiftUI body:
MarkdownInlineView(content: content)
```

Call native preparation on the main actor, outside body. One native SwiftUI Text per prepared sequence. Links are intentionally inert and image/other unsupported inline content has visible fallback. There is no native block dispatcher or Markdown-string view yet.

On macOS, launch the interactive specimen:
```sh
swift run SwiftUIMDSpecimen
```

- [Architecture and scope](Docs/NR00-ARCHITECTURE.md)
- [AST-to-IR contract](Docs/NR01-SEMANTIC-CONTRACT.md)
- [Native inline contract](Docs/NR02-NATIVE-INLINE-TEXT.md)
- [Wave plan](Docs/ROADMAP.md)

Swift 6.0+; SwiftGFM pinned exactly to 1.1.0. Run `swift test` with GitHub dependency access. Linux qualifies portable tests; macOS additionally builds/tests native views and the specimen. Other Apple platform qualification remains open. Apache-2.0. Textual 0.5.0 is an architectural reference only, not a dependency or source donor.
