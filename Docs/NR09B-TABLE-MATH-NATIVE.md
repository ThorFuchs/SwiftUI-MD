# NR09B — typed table math through native attachment composition (RED)

Stacked on PR #19 candidate `38e047424482567e428bbadd515d5c07fe7a1a68`, which admits the exact merged
Swift-GFM producer `0cbe61ebe8cc513dc314ea121020a7133eb913c1` under the
explicit `enabledIncludingTableCells` parser profile.

The first native RED witness uses the real `NativeRichDocumentSession`
and a deterministic PDF provider. It requires actual table-cell formula
occurrences to enter the existing bounded rich-artifact request path,
preserve their exact PreparedNodeID and decoded-cell source, become
measured inline attachments, and render through the existing native
SwiftUI Grid. The old `.enabled` profile must continue to leave table
dollars literal. It compares rendered native table output against the
literal fallback; no second Markdown parse or source scanning is allowed.

A dedicated Studio macOS job is scoped to this private, owner-authored
branch and uses the existing labels
`self-hosted, macOS, ARM64, macos-27, scc-studio`, Xcode 27.2 and
Swift tools 6.4+. The hosted macOS-15 lane remains unchanged and may
continue to report its known Swift 6.1.2 infrastructure HOLD.

RED expected: current native rich traversal excludes table cells, so
the exact table formulas do not reach the provider or the native Grid.
No implementation or acceptance claim in this commit. PR #18 and #19
remain unchanged; no merge or release.

The Studio Xcode 27.2 qualification job is defined in the stacked base branch `wave/nr09b-table-math-studio-base`; this keeps the parent PR #19 branch and its portable-only qualification unchanged.

CI infrastructure is tracked separately in [PR #21](https://github.com/ThorFuchs/SwiftUI-MD/pull/21); this PR is stacked on that branch so its pull-request workflow can execute the Studio lane.

## Native implementation candidate

The native rich occurrence and plan traversal now includes actual table
cells in row/cell order. The existing session/provider path therefore
requests only producer-admitted typed math occurrences with their original
revision-scoped IDs. The immutable math presentation exposes an occurrence
to attachment index derived from completed inline presentations; duplicate
IDs are refused and the map is revision-scoped.

The semantic table preparation accepts this presentation as a separate
input and selects only attachments whose IDs exactly match that table's
actual cell runs. Explicit host attachments and resolved math for the same
occurrence conflict and are refused. No unknown attachment is silently
rebound, no source is reparsed, and no formula is inferred from dollar text.
The existing SwiftUI Grid consumes the same presentation through
MarkdownInlineView. A real-provider integration witness and a semantic
table composition witness cover both paths. Xcode 27.2 macOS execution
remains the required native GREEN gate; the hosted macOS-15 runner's
Swift 6.1.2 HOLD is not counted as native qualification.

The native pixel witnesses use an explicit sRGB primary rather than the semantic SwiftUI `Color.green`, so the assertions measure deterministic rendered pixels rather than a platform palette color.

### Pixel-witness correction

Both semantic-table fixtures now paint an explicit sRGB primary green (`Color(.sRGB, red: 0, green: 1, blue: 0)`) rather than semantic `Color.green`. The latter resolved to the platform palette value observed in the first Xcode 27.2 run, so the former makes the pixel assertion test the attachment's actual deterministic output. The new exact head must pass both semantic-table pixel witnesses before acceptance.
