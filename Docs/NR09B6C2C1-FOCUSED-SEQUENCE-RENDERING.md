# NR09B.6c.2c.1 — focused native sequence rendering (RED)

**Status:** stacked test-first candidate. Exact predecessor PR #35 GREEN candidate `414f1c5da349c0b0601d2007ebc30751e7a5fb2c`, tree `a76bbf7c0453fb0b6e22fcc19d4a309c155515d5`. Full native qualification of #35 is still outstanding: Linux passed, two macOS jobs cancelled before runner assignment. The new main `81e345dc1c961dd426884054dd293bef9b72b671` independently qualified [post-merge](https://github.com/ThorFuchs/SwiftUI-MD/actions/runs/46946715883). Do not merge this slice or claim observed RED until the predecessor is accepted.

## Scope: structural focus at the admitted width

The existing immutable NativeSemanticDocumentPreparation already stores each admitted direct sequence, revision, style selection, original ancestor breadcrumbs, prepared block values and its actual width. NativeSemanticSequenceContent is the same root/child renderer. Focus is selecting one existing sequence, not a second document or parser, layout measurement, style root, editable anchor or provider lifecycle.

- Preserve the existing root initializer. Add a failable NativeSemanticSequenceView(preparation:focusing:) and immutable selected sequenceID. Accept only a sequence admitted by that preparation; retain the exact preparation by value. Foreign revision, nonexistent or deferred sequence (including endnote body), invented table or leaf container refuse; no fallback to root. Root is a valid explicit focus.
- Both initializers must use the same NativeSemanticSequenceContent and environment/provider isolation. When focused on an item/quote's direct child sequence, omit ancestor container wrappers (rail, surface, marker, item gap); preserve each direct block's own prepared style, local spacing, descendants, and attachments. No new preparation or I/O on focus selection. Preserve original breadcrumbs and occurrence identities; host owns navigation state and can return to root or an admitted parent.
- Retain the actual admitted sequence width in this first slice. A view cannot reuse a measured table/marker layout at an unrelated width. Expanded focus reflow (.2c.2) must use an explicit width-sensitive preparation contract with the original context and current admitted attachments, not scaling or reusing stale geometry. Interactive breadcrumb controls/gestures and View Markdown integration follow separate host/UI gates.
- Same-revision resource/style/width changes require the host to supply a new native preparation, and choose a current sequence ID against it. Old immutable views may continue to represent their original snapshot; no cross-preparation hidden state or global focus registry. No editor or pagination.

## Named RED acceptance

Three appended native methods, original test file prefix and assertions byte-identical:
1. `nr09bFocusedSequenceReusesRootAndActualNestedContent`: explicit root focus matches actual root pixels, nested list-item focus uses actual prepared leaf at admitted width, preserves role path/breadcrumbs, compares against the existing direct semantic paragraph renderer, omits ancestor marker/surface and restores root unchanged.
2. `nr09bFocusedSequenceKeepsAdmittedAttachmentsAndCurrentPreparation`: focus retains image/math art and semantic IDs, same revision re-prepared without art at a new width refuses stale attachment reuse and preserves literal fallback. Actual painted pixels.
3. `nr09bFocusedSequenceRefusesForeignAndUnadmittedTargets`: positive current quote/root controls; nonexistent table/list/footnote and foreign revision focus refuse.

Expected on exact source after admitted predecessor: 106 portable passes; 84 native starts, 81 predecessor passes, exactly three new nil-initializer failures. The previous nil/compile/runner/evidence distinctions remain. Existing inventory unchanged on RED. GREEN requires 84 native methods and four new PNGs focus-root, focus-item, focus-bound, focus-revoked plus full previous gates. No assertion may be relaxed to obtain GREEN. No release or merge before exact full qualification. Expanded width and product UI are not claimed.
