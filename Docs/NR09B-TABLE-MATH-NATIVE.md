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

The Studio qualification job is defined in the stacked base branch `wave/nr09b-table-math-studio-base`; this keeps the parent PR #19 branch and its portable-only qualification unchanged.

CI infrastructure is tracked separately in [PR #21](https://github.com/ThorFuchs/SwiftUI-MD/pull/21); this PR is stacked on that branch so its pull-request workflow can execute the Studio lane.
