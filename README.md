# SwiftUI-MD

A document-oriented, native SwiftUI Markdown rendering package. GFM semantics are owned by SwiftGFM; rendering is a derived, immutable projection. No WebView, HTML DOM, editor state, document mutation or custom rendered-text selection engine.

**Status: pre-release.** No version is published, and the API is not yet stable. Main contains:

- the semantic native renderer (the View Markdown resolved theme, with an embedded canonical default; `markdownV2` only);
- tables, lists, quotes, code, endnotes and images;
- host-authorized links, with accessibility and localized navigation;
- the optional Swift Math Engine, highlighting and rich-artwork adapters;
- a cross-renderer comparison against View Markdown (NR09D/NR09E).

The remaining work toward a first release is the public API review, DocC, the minimum-OS runtime matrix and the release itself (NR10). See the [audit and completion plan](Docs/NR10-AUDIT-2026-12-09.md) and [ROADMAP](Docs/ROADMAP.md).

## Portable preparation

```swift
import SwiftUIMDCore

let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
```

Consumers can also prepare an existing SwiftGFM parse through `prepare(parsed:)`. The whole document supplies context. Raw source is retained; backend source positions are not editable byte ranges.

## Native document presentation (Apple platforms)

```swift
import SwiftUIMD

MarkdownView(markdown: source)
// In a host ScrollView, opt in to lazy top-level blocks for large documents:
MarkdownView(markdown: source, style: hostSnapshot, layout: .lazy)
```

Without `style:` the view uses the embedded, donor-verified canonical default resolved-wire snapshot; a host passes a validated `SemanticStyleSnapshot` instead. A markdownV1 snapshot is refused explicitly and shown as a visible failure. The source-driven view owns a persistent session for its SwiftUI identity. Exact UTF-8 and parser profile drive bounded portable preparation; semantic style, color scheme and width drive native preparation. The host owns the scroll container. No parsing or compilation in body. For explicit prepared-document consumers:

```swift
import SwiftUIMD
import SwiftUIMDCore

// Prepare once, outside SwiftUI body, on the main actor.
let display = PreparedDisplayDocument(try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown."))
let selection = try SemanticStyleSelection(snapshot: .canonicalDefault(), mode: .light)
let plan = SemanticCompoundCompositionPlan.prepare(display, selection: selection)!
let preparation = try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 640)!
// In a SwiftUI view:
NativeSemanticSequenceView(preparation: preparation)
```

The host owns outer paper/padding and scroll. The explicit prepared path is width-specific: reprepare on changed revision, style, color mode or width; it does not use the view-owned cache. `MarkdownInlineView` remains available. Links remain inert; unadmitted images retain literal fallback. Raw markup and unsupported blocks get visible fallback. Tables use native SwiftUI Grid, with horizontal scrolling when the intrinsic grid does not fit. No rich fence execution or renderer-owned document selection.

## Prepared inline attachments

NR06 adds a bounded, explicit inline API. A host supplies `InlineAttachmentMetrics` (width, ascent, descent in points), a prepared SwiftUI `Image` artwork and a label via `NativeInlineAttachment`. Bind to exact `PreparedNodeID` occurrences using `NativeInlineTextRenderer.prepare(projection, attachments: ...)`; display the result with `MarkdownInlineView`. Only typed image-fallback slots are admitted in this wave; missing bindings remain literal fallbacks. No image fetching or Markdown math recognition.

Native Text reserves space and a custom TextRenderer paints the artwork at the resolved line baseline. No separate overlay views, geometry feedback, or source reparsing.

## Optional rich artwork (NR07A)

`Adapters/SwiftUIMDRich` is an explicit Apple-only, Swift 6.4 local package. It requires compatible Swift-KaTeX 0.2.1 and Swift-Mermaid 0.1.5 releases, using their local offscreen WebKit hosts to prepare PDFs. The root remains WebKit-free. `NativeRichMarkdownView(markdown:provider:)` renders actual `math` and `mermaid` fences via native PDF drawing. Pending/failed blocks retain source. NR07B.2 opts into typed dollar math in NativeRichMarkdownView; inline formulas use the NR06 baseline-aware TextRenderer. Ordinary MarkdownView and MarkdownPreparer default to disabled math recognition. Pending/failed formulas retain delimited source. No extra Markdown parser.

See the [adapter README](Adapters/SwiftUIMDRich/README.md).

On macOS:
```sh
swift run SwiftUIMDSpecimen
```

- [Architecture and scope](Docs/NR00-ARCHITECTURE.md)
- [AST-to-IR contract](Docs/NR01-SEMANTIC-CONTRACT.md)
- [Native inline contract](Docs/NR02-NATIVE-INLINE-TEXT.md)
- [Standard block contract](Docs/NR03-NATIVE-BLOCK-RENDERING.md)
- [Compound block contract](Docs/NR04-NATIVE-COMPOUND-BLOCKS.md)
- [Preparation lifecycle contract](Docs/NR05-PREPARATION-LIFECYCLE.md)
- [Attachment layout contract](Docs/NR06-NATIVE-ATTACHMENTS.md)
- [Transitional rich artwork](Docs/NR07A-TRANSITIONAL-RICH-ARTIFACTS.md)
- [Source-driven math contract](Docs/NR07B2-SOURCE-DRIVEN-MATH.md)
- [Wave plan](Docs/ROADMAP.md)

Swift tools 6.4+ (Swift 6 language mode); SwiftGFM requires the compatible release range starting at the published 1.2.0 (typed AST and table mathematics). Qualification retains exact resolved release, tag and checkout receipts. Declared Apple deployment floors: macOS 15 and iOS/iPadOS 18; the minimum-OS runtime matrix is not yet qualified. See [platform policy](Docs/PLATFORM-POLICY.md). Run `swift test` with GitHub dependency access. Linux qualifies portable tests; macOS additionally builds/tests native views and the specimen. Other Apple platform qualification remains open. Apache-2.0. Textual 0.5.0 is an architectural reference only, not a dependency or source donor.

## Optional native syntax highlighting (NR08A/B)

The local [SwiftUIMDHighlight adapter](Adapters/SwiftUIMDHighlight/README.md)
uses Swift-Highlight 1.1.0. Keep the analyzer instance in host state:

```swift
import SwiftUI
import SwiftUIMD
import SwiftUIMDHighlight

@MainActor
struct Reader: View {
    let source: String
    @State private var analyzer = CodeHighlightPreparation()

    var body: some View {
        ScrollView {
            MarkdownView(markdown: source, codeHighlighting: .init(provider: analyzer))
        }
    }
}
```

The same optional parameter is available on NativeRichMarkdownView. Omit
it to retain the original literal code path. NativeCodeTheme is independent
of analysis and supplies explicit foreground/background and scope styles.
Completed analysis is reused on theme/style changes; width is a layout
input only. No analysis in body. The root and existing rich adapter
manifests remain unchanged. See the [NR08B contract](Docs/NR08B-NATIVE-CODE-RENDERING.md).


## Optional host-admitted images and diagrams (NR08C)

Supply decoded PNG/JPEG artwork from bytes explicitly admitted by the host.
The catalog is bound to the exact Markdown source and opaque, parser-provided
image destination keys. No built-in URL/file/network loading. For example,
prepare these values outside view body:

```swift
import SwiftUIMD
import SwiftUIMDCore

let artwork = try NativeRasterImage(data: admittedPNGBytes)
let key = MarkdownImageResourceKey("assets/cover.png")!
let resources = NativeImageResources(source: source, images: [key: artwork])
// In the host view:
MarkdownView(markdown: source)
    .nativeImageResources(resources)
    .nativeDiagramLayout(.naturalWidth)
```

The same modifiers work on NativeRichMarkdownView. Single unlinked image
paragraphs fit the available width without enlargement; inline images use
NR06's measured TextRenderer attachment. Missing/refused images stay literal;
image and math attachments compose in one native text sequence. Mermaid vector
PDFs default to fit; naturalWidth keeps intrinsic dimensions and uses native
horizontal overflow scrolling. Table-cell images, animated images, SVG,
resource fetching and interactive zoom are not part of this slice. See
[NR08C contract](Docs/NR08C-IMAGES-AND-DIAGRAMS.md).

## Integrated rich-document consumer (NR08D)

The qualification-only local package at `Qualification/NR08D` consumes both existing optional adapters in one SwiftUI document. It includes an authored fixture, an integrated specimen with live controls, and real-provider session/visual regression tests. It is not a new production package or dependency. See [NR08D contract](Docs/NR08D-INTEGRATED-RICH-DOCUMENTS.md).

```sh
swift run --package-path Qualification/NR08D SwiftUIMDIntegratedSpecimen
swift test --package-path Qualification/NR08D
```

## Canonical semantic style intake (NR09A)

View Markdown remains the owner of `ResolvedDocumentTheme` and resource resolution. `SemanticStyleSnapshot(encodedTheme:)` admits its versioned resolved JSON values, without app dependencies, CSS, arbitrary fonts or a second theme resolver. `SemanticStyleSelection` keeps window-local mode and reading adjustments separate. Native projection is NR09B, not yet claimed. See [NR09A contract](Docs/NR09A-SEMANTIC-STYLE-CONTRACT.md).
