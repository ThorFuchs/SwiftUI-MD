# NR09D: cross-renderer semantic comparison

NR09D compares the native semantic renderer with the ViewMarkdown donor
renderer (pinned CSS projector `814c00c5`). The comparison is per role and
property, against the approved contract. Every difference is classified
explicitly. NR09D does not promise pixel-identical output.

## Owner decisions (2026-12-09)

- **NR09B-C01: the native contract is kept.**
  - A task item is a list item plus its explicit task values.
  - The donor stylesheet sets an absent task value to
    `font-family: inherit` (and likewise for size, weight and style). That
    skips the list-item declaration on the same element, so a task item
    falls back to the list's font. This is recorded as a donor defect.
  - Proposed donor fix (not done here): emit no declaration for an absent
    task value, so the `main li` rule still applies.
- **Depth.** The comparison runs in two steps:
  - D.1: a portable, declaration-level comparison.
  - D.2: a computed comparison in WebKit on macOS, with side-by-side
    evidence.

  WebKit is used only in a separate qualification package. It stays out of
  the root package and out of the visible renderer.

## Slices

| Slice | Content | Platform |
| --- | --- | --- |
| D.1 | Author-cascade model of the donor's actual stylesheet against the native Core projections; generated matrix `NR09D-DECLARATION-MATRIX.md` | Linux + macOS |
| D.2 | Donor HTML + CSS in an offscreen WKWebView: `getComputedStyle` and element boxes against the native prepared geometry, with tolerances, plus side-by-side screenshots | macOS (qualification only) |
| D.3 | Owner review of the side-by-side evidence and the final difference list | manual |

## D.1: declaration-level comparison

`Qualification/NR09A/Tests/SemanticStyleWitnessTests/NR09DDeclarationComparisonTests.swift`

- **Fixtures** (both in light and dark mode):
  - The embedded canonical default, converted field by field to the donor
    model.
  - An authored "varied" theme with explicit and absent values per role,
    including the C01 configuration: a list-item font and a task item
    without a font.
- **Donor side.**
  - The real `ReaderThemeCSSProjector.project` stylesheet is parsed into
    rules.
  - A small author-cascade model evaluates it along the element chain
    `:root > body > main > …`. The model covers:
    - specificity tiers per selector, with ties broken by stylesheet order;
    - `inherit` and `bolder`;
    - `rem` resolved to 16 px;
    - inherited properties (font-family, font-size, font-weight,
      font-style, color, line-height) versus non-inherited ones (margins,
      background).
  - User-agent defaults are outside the model; D.2 measures them.
- **Native side.** The Core projections:
  - `SemanticTypographyProjection`;
  - `SemanticPaintProjection` (foreground, surface);
  - `SemanticGeometryProjection` (leading, block spacing).
- **Paths compared.**
  - Paragraph, h1–h6, quote, paragraph in a quote and code.
  - Inline strong, emphasis, link, strikethrough and inline code.
  - Both list kinds, plus list item and task item, each with and without a
    paragraph.
  - Table, header cell and body cell.
- **Result: 756 comparisons, 752 equal, 4 classified differences.** All 4 are
  NR09B-C01: the task-item font and the font of the paragraph inside a task
  item, in the varied fixture, in light and dark mode.
- **Strict.** An unclassified or vanished difference fails the test.
- **Matrix.** With `NR09D_MATRIX_OUT`, the test writes the full matrix. CI
  regenerates it and compares it with `Docs/NR09D-DECLARATION-MATRIX.md`.

### D.1 limitations

- **Author cascade only.** The model is a deliberate subset of CSS and has no
  user-agent stylesheet. Computed values therefore remain D.2's question:
  for example `strong` with an inherited weight, heading margins without an
  author value, or `em` without a slant.
- **Properties not compared** in D.1:
  - text alignment and first-line indent;
  - measure and list indent;
  - markers and checkboxes;
  - table rules and padding;
  - text decoration.
- **Not values.** Font availability and fallback, and the native point
  conversion, are not compared values.

## CI evidence

Recorded per slice below.
