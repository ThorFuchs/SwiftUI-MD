# SwiftUI-MD

A document-oriented, native SwiftUI Markdown rendering package. GFM semantics are owned by SwiftGFM; rendering is a derived, immutable projection. No WebView, HTML DOM, editor state, document mutation or custom rendered-text selection engine.

**Status:** private NR00/NR01 foundation candidate. The portable `SwiftUIMDCore` product is the only product in this slice. Native `SwiftUIMD` views, attachments, styling and rich-render providers follow separate qualification waves; no native UI or release is claimed.

## Foundation

```swift
import SwiftUIMDCore

let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
// document.blocks is a typed, immutable render projection.
```

A consumer may also prepare an existing SwiftGFM parse through `prepare(parsed:)`. The entire document, not each paragraph, supplies its context. Raw source is retained, backend source positions are not editable byte ranges, and projection identities are scoped to a single preparation revision. No I/O or resource loading is performed by the core.

- [Architecture and scope](Docs/NR00-ARCHITECTURE.md)
- [AST-to-IR contract and coverage](Docs/NR01-SEMANTIC-CONTRACT.md)
- [Wave plan](Docs/ROADMAP.md)

## Development

Swift 6.0+ toolchain; SwiftGFM is pinned exactly to 1.1.0. Run `swift test` in an environment with GitHub dependency access. The first CI matrix runs Linux and macOS. Native SwiftUI rendering requires a later Apple SDK proof.

Apache-2.0, as initialized by the repository owner. Textual 0.5.0 is an architectural reference only, not a dependency or source donor.
