# NR09B.7c.4: retire the legacy native renderer

Owner decision (NR10, 2026-12-09): retire and remove the legacy
`NativeMarkdownStyle`/`NativeMarkdownRenderer` path. Semantic style is the
only native style.

## 7c.4a: qualification consumers use the production semantic session

The adapter and NR08D qualification tests no longer drive
`MarkdownView(document:)`, `NativeRichDocumentSession`,
`NativeCodeHighlightSession` or `NativeImagePresentationSession`. They drive
the production `NativeSemanticDocumentSession` with the canonical default
style and render the exact `NativeSemanticPresentationView` that the public
source views show. Test function names, fixtures, providers, evidence file
names and pins are unchanged. No production code changes in this step.

Ported:

- `SwiftUIMDRich`: `actualKaTeXArtworkDrawsThroughNativeBlockAndNR06Attachment`,
  `actualSourceDrivenMathAndMermaidUseTypedOccurrences`,
  `actualLegacyProviderRunsProductionSessionAcrossAppearanceAndRefusal`,
  `realMathAndMermaidComposeWithHostImagesAndDiagramLayout`. A shared
  `SemanticFixtureSupport.swift` was added; it contains no tests.
- `SwiftUIMDHighlight`: `actualSwiftHighlightTokensDrawInNativeCodeBlocksAcrossThemesAndWidths`.
- `NR08D`: both integrated tests. The harness is now one semantic session.

Semantic differences, stated rather than hidden:

- Each width is a separate width-specific native preparation. Snapshots
  render the preparation at its prepared width.
- Inline formulas are measured attachments. A refused inline formula stays
  delimited source text and is not a binding entry. Counts are expressed as
  attachments plus block artwork: 6 ready = 4 inline + 2 blocks.
- Statistics: `nativeBuilds` becomes `planBuilds`, `projectionBuilds`
  becomes `nativePreparations`, and analysis attempts are per session. The
  receipt keys are renamed accordingly.
- NR08D "style change" is now a host reading adjustment (`textPercent 110`)
  on the same revision, because `.system`/`.editorial` no longer exist. The
  rich key is unchanged, so the producer is not called again: 12 calls,
  where the legacy session's full reset made 13.
- The diagram block witness adds the semantic code block's admitted local
  spacing to the expected heights.
- The partial "image-only" publication is witnessed by a presentation of
  the same source without a rich provider.

The native result is confirmed only by macOS CI.

### 7c.4a CI correction

The first macOS run of `7616fc0` failed to compile the rich adapter tests:
`main actor-isolated property 'preparation' can not be referenced from a
nonisolated context` (`SemanticFixtureSupport.swift:35`, `:42`). The
presentation value is `@MainActor`; the helpers `semanticRoot`,
`semanticQuoteChildren` and the NR08D `FixtureBlocks.init` are now
`@MainActor`. Test-only change, no assertion changed.
