# NP00 — Native block fragmentation contract

**Status:** architecture decision / future implementation contract; no public API or runtime capability is introduced by this document.

**Owner direction:** 2026-12-02. Native blocks shall own their internal fragmentation capability. Native pagination is a later rendering/layout track, not a requirement for the initial native reader.

**Reference implementation intake:** SwiftUI-MD main `fa392d31e2026071d360df4f4cf931dc0dbf596a`, tree `9715b63a7713ca2b890cdd8e524ea0726cccfec0`. Existing structural authority: [SemanticBlockSequence](../Sources/SwiftUIMDCore/SemanticBlockSequence.swift), [NativeMarkdownRenderer](../Sources/SwiftUIMD/NativeMarkdownRenderer.swift) and [NR09B reader closure decisions](NR09B-READER-CLOSURE-DECISIONS.md). The [roadmap](ROADMAP.md) defines delivery gates. These are source/design anchors, not evidence that pagination exists.

## 1. Scope and terminology

This is a native contract inspired by [CSS Fragmentation Module Level 3, W3C Candidate Recommendation, 4 December 2018](https://www.w3.org/TR/2018/CR-css-break-3-20181204/), especially its fragmentation model, break control and split-box decoration. It is not a CSS implementation or conformance claim. No CSS parsing, DOM, WebView or Typst layout is required by the pagination mechanism. Optional existing rich-artifact providers keep their independent contracts.

- **Fragmented flow:** the ordered prepared semantic block sequence of the selected document/container.
- **Fragmentainer:** a layout container with explicit available inline and block extents; in the first NP implementation, a page content rectangle.
- **Fragment:** a presentation of a contiguous portion of one prepared block, possibly with explicitly admitted continuation decorations.
- **Break opportunity:** a boundary admitted by the block's own semantics and current measured layout. A hard admissibility constraint is distinct from a break preference.
- **Continuation:** an opaque, revision- and layout-bound position in the same block, not new source, a new semantic node or a persistent editor anchor.

Use Swift 6.4+ and the existing Apple deployment policy (macOS 15 / iOS 18). Do not require a pagination-aware view tree or page metadata for continuous rendering. The first reader release shall remain unaffected.

## 2. Ownership and layering

1. SwiftUIMDCore retains source, actual parsed semantics, revision-scoped block/occurrence identity and the direct hierarchy. Pagination shall never reparse Markdown, flatten the semantic hierarchy, infer syntax or create editing authority.
2. Each native block rendering adapter owns measurement and legal internal break opportunities. The block may choose atomic treatment, a finite family of admissible boundaries, or explicit refusal. The block supplies the presentation and continuation of a chosen fragment. A block never decides its global page number, moves unrelated blocks, or triggers resource I/O.
3. A portable ordered layout planner owns placement, remaining page capacity, break preference resolution, page creation and bounded progress. It requests measurements/offers from the native adapter through an orchestration layer; the planner does not inspect text glyphs, list/tree internals, SwiftUI views, or a provider's opaque token.
4. A native Fragmentainer consumes an immutable page/fragment placement plan with the same resolved style and admitted artifacts. It does not choose breakpoints or reinterpret source.
5. The host owns page format, margins, reading/export policy, resources and document style. It can select continuous or paged presentation. Editing transactions, persistent anchors, clipboard and document mutation remain a separate host/editor concern.

The extension seam belongs beside native block preparation, not in every SwiftUI view's body. Existing blocks may be wrapped by an atomic adapter. Do not force new protocol conformances or placeholders into NR09/NR10 to satisfy this decision. Future block implementations should state their intended fragmentation capability and preserve enough structure and identity to support it.

## 3. Conceptual interface (not compilable API)

The following Swift-like signatures describe responsibilities, not public names, stored types or a commitment to SwiftUI's measurement internals. Concrete types and actor boundaries must be reviewed in NP01. Native measurement/rendering is main-actor-owned; portable planning consumes immutable value receipts or explicit requests/results.

```swift
// Illustrative future contracts only.
@MainActor
protocol NativeBlockFragmentationProvider {
    func measure(
        _ block: PreparedNativeBlock,
        at width: LayoutWidth,
        context: FragmentationIdentity
    ) throws -> BlockMeasurement

    func offerFragments(
        of block: PreparedNativeBlock,
        from start: ContinuationPosition,
        fitting remaining: BlockExtent,
        context: FragmentationIdentity
    ) throws -> FragmentOfferSet

    func prepareFragment(
        _ selection: AdmittedFragmentSelection,
        context: FragmentationIdentity
    ) throws -> PreparedNativeFragment
}
```

A measurement binds exact block identity, width, layout context and actual extent. An offer is an immutable finite/bounded description of a contiguous prefix of the remaining block, including its measured total extent (all applicable decoration included), exclusive end position, stable choice identity and completion or next continuation. It may be a whole-block offer. A non-fit result distinguishes deferral to a fresh container, unfit at full extent, invalid/stale input, unavailable measurement and budget refusal. No offer or token grants source mutation.

The planner selects an admitted offer; it does not synthesize a continuation or split a rendered screenshot/rectangle. The provider MUST validate the selection and refuse a foreign revision, block, measurement identity or incompatible geometry. The prepared fragment MUST match the accepted measurement within a declared, independently qualified tolerance. If it does not, invalidate/replan or refuse; never crop to hide a mismatch.

No public ABI promise is made by this sketch. Atomic providers may implement the future contract without exposing their internal structure.

## 4. Capability policy

Initial NP (NP01–NP03) shall admit only atomic blocks. It is a useful native pagination subset independently of internal splitting. Subsequent gates may admit the following capabilities only after native measure/render and conservation witnesses.

| Prepared block | Initial NP capability | Later legal boundaries / constraints |
| --- | --- | --- |
| Heading | Atomic | Keep with following content is planner policy; no internal split initially |
| Paragraph | Atomic | Actual laid-out line boundaries; preserve shaping, links, run roles, bidi and inline attachment integrity; widow/orphan rules only after proof |
| Code block / raw HTML source | Atomic | Admitted logical or visual line policy, exact source/scopes, continuation decoration; never execute HTML |
| Image, display math, diagram | Atomic | Remain atomic unless an independently admitted capability exists; no arbitrary cropping |
| Thematic break / opaque fallback | Atomic | No synthetic internal boundary; retain diagnostics |
| List | Atomic | Between direct items; preserve original ordinal, marker, task state and item-owned child sequences; deeper splitting requires separate admission |
| Quote | Atomic | Between direct child blocks; preserve rail/surface/style and ancestor context |
| Table | Atomic | Between actual rows; common measured column tracks, repeat headers as presentation-only decorations; do not split cells by default |
| Endnotes | Atomic in their selected block/container | Between actual definitions or admitted child blocks; retain original numbering and backlink identities, not page-bottom footnote placement |

A repeated table header or continuation label MUST be classified as presentation-only, tied to original semantic identity and excluded from unique semantic coverage accounting. It shall consume measured page capacity. Every source-backed unit is covered exactly once in document order. No duplicate provider request or invented source ID is required merely to display the same prepared artifact on a continuation.

## 5. Atomic pagination and overflow

NP02 begins with fixed positive finite page content width/height, nonnegative finite measured extents and explicit inter-block spacing. Use ordered greedy packing: take the longest contiguous prefix that fits the remaining content rectangle; then start the next page. Do not reorder content or choose an unrelated later block to fill a gap. For independent fixed-size fitting atomic blocks with nonnegative fixed adjacent gaps, no forced/avoid constraints and no page-dependent measurements, longest-prefix packing minimizes page count. The planner is linear in admitted block count in this restricted model; native measurement is separate.

Define page-edge spacing explicitly. Initial policy: retain resolved internal block decoration, apply the admitted inter-block gap only between blocks on the same page, and omit that gap at page start. No accidental carry-over of continuous sibling spacing and no inferred CSS margin semantics.

A block that does not fit the remaining space moves to a fresh fragmentainer once. A block that cannot fit a fresh fragmentainer returns an explicit oversized refusal in the first NP implementation (with original block identity and required vs available extent). The continuous reader remains an available host fallback. Any later overflow-page, scroll, fitting or scaling policy must be explicit, separately measured, and must not silently alter text, lose content or truncate PDF output.

The planner MUST consume content or produce a bounded explicit terminal result. Reject invalid, nonfinite or negative measurements; enforce finite page/work/depth/offer limits, checked geometry arithmetic, cancellation and repeated-state detection. A continuation MUST strictly advance in its block-owned order even for zero-height content. No empty-page retry loop.

## 6. Boundary policy and later splitting

NP04 introduces explicit break-before/after/inside preferences and keep-with-next at actual sequence boundaries, independent of hard block admissibility. A forced boundary takes precedence over a soft avoid preference; neither may invent an internal breakpoint prohibited by the block. Resolve competing constraints deterministically; if soft preferences must relax to make progress, report the relaxation under a documented priority order. NP05 admits fragment-specific edges, repeated headers, border/surface continuation, and actual widow/orphan constraints only where the provider can prove them. No claim of optimal page count after introducing general break constraints, variable extents or internal fragmentation.

Use the existing semantic sequence index as authority for quote/list/footnote child hierarchy. Table rows remain table-owned structural values, not synthetic document blocks. No flattening or new parser. Retain style inheritance across continuation or focused sequence presentation.

## 7. Identity, cache, invalidation and conservation

Measure and prepare from the same immutable admitted revision, parser profile, block/occurrence identity, resolved style and environment snapshot (including width, typography/font resolution, layout direction and scale where relevant), attachment geometry and resource/provider generation. Include all geometry-affecting fragment decoration and continuation context. Cache only exact compatible receipts; bound cache/work and do not infer equality from a hash alone. Source revision identity is snapshot-local; never reuse an opaque token across a new source revision without an independently admitted mapping.

Measurement-affecting changes invalidate affected receipts and all dependent page placements. A paint-only change may reuse geometry only after an explicit proven equivalence contract. A provider completion or revocation is accepted only under current generation/identity; remeasure and repaginate where geometry changes. NP07 may restart from the earliest affected page and reuse a suffix only if input, boundary state and placement identity provably converge. Full recomputation is the reference behavior. Cancellation and stale completion cannot publish into a newer plan.

Semantic conservation is over the actual prepared content and admitted occurrence IDs, not inferred Markdown byte ranges. Retain exact original document bytes separately. Concatenate logical fragment coverage in order and recover precisely the admitted semantic coverage of the original block, including explicit fallback/refusal dispositions. No source edits, duplicated semantic content or dropped attachments.

## 8. Acceptance and exclusions

NP00 requires architecture review only; it modifies no implementation. NP01+ require separate exact-source qualification:

- Atomic planner: exact-boundary fit, ordered conservation, empty flow, zero-height content, oversized and invalid geometry refusal, bounded termination, fixed-gap fixtures and an exhaustive small-instance minimal-page comparison.
- Native measurements: actual block rendering at matching proposed widths, wrapping, rich fallback/admission/revocation, list/table/quote composition and declared tolerance; no layout feedback in SwiftUI body. Native/offscreen evidence plus separate SDK/minimum-runtime scope.
- Fragmentation: ordered coverage, strictly advancing continuation, duplicate/stale/foreign refusal, decoration extent, keep/force conflict handling, table header accounting, nested hierarchy and attachment integrity. Actual text-line splitting requires a proof of native layout access and shaping conservation rather than cutting a measured rectangle.
- Incremental: compare against full recomputation across source/style/width/resource changes and cancellation, including invalidation before the first changed boundary.
- Independent native PDF/export admission, if pursued; do not infer printable output from a screen page preview.

No pagination implementation, block splitting, public API freeze, minimum-OS claim, editor feature, new dependency, release, or change to the current NR09B/C/D and NR10 critical path is implied. NR07C remains independently deferred. The continuous native reader uses its existing block views with no required page state. App integration and unified producer dependency selection remain separate.
