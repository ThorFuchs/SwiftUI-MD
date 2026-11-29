# NR09B — native semantic style projection

## Exact intake and first RED gate

Stack on the functionally accepted NR09A candidate
4babff98c147392599e474cac98e4d1143d56929 (tree
ca7420437d423879dd1d9923082a6079cc10ce85). PR #14 remains unmerged.
Canonical authority is its exact pinned ViewMarkdown TB01F3B.3 donor.
Do not regenerate the wire mirror or repin any dependency for this wave.

First slice NR09B.1/.2 is test-first context conservation and explicit
text-declaration provenance. The existing InlineTraits OptionSet remains
a compatibility projection; it cannot distinguish ordered nesting. Add an
outer-to-inner role path directly during typed AST projection, preserve it
through InlineDisplayRun, including link wrappers and cataloged rich
leaves. Image alt text has its own independent label context. Do not
derive roles from source ranges, delimiters, text or another parser.

Derive block/list/table context from existing prepared hierarchy, never
reparse. Body is the text root; paper is a separate surface. Task item is
a structural role with ordinary list-item declarations as its base, even
in v1. Row/cell roles are distinct; profile activation filters style
declarations, not structural identity. No synthetic marker occurrence ID
in this slice. Index is revision scoped; unknown/foreign IDs refuse.
Preserve rich occurrences, exact source bytes, AST table alignment and
read-only task state.

Text declaration ownership covers font, foreground, size, weight and
slant in this first slice. Closest applicable explicit value wins, except
the actual donor's direct list/task/quote paragraph contextual overrides,
property by property. Task style overlays list item; no blind
grandparent override of a paragraph. Table foreground follows row then
cell when explicitly set. V1/v2 activation is explicit; reserved and
outside-profile declarations cannot gain support. Preserve explicit
normal/none/zero in the admitted snapshot. Decoration paint propagation,
relative weight, line leading/alignment, spacing, default/fallback policy
and final computed geometry are not inferred from this provenance API.

The new public boundary in SemanticRoleContext.swift is deliberate RED
scaffolding: empty paths/no declaration owner, never a claimed renderer.
Seven new focused Swift Testing methods expect actual behavior and
exercise genuine prepared input, including typed math, independently
authored admitted semantic values, both profile versions and revision
conservation. No existing test is removed or changed. The independent
NR09A donor witnesses are untouched. Actual donor differential context
witnesses will follow as part of the GREEN context qualification.

Expected RED is compiled and named assertion failures in the seven new
tests, with all preceding root tests passing; a compiler/dependency or
toolchain failure is HOLD, not RED. Run:
    swift test --filter nr09b
    swift test
Retain exact commit/tree, toolchain, named start/pass/fail inventory and
logs. Actual results pending. No native projection, merge or release.

## Subsequent gates

- GREEN context: ordered path conservation, deterministic property-specific
  declaration ownership, exact donor differential witnesses and regression.
- B.3 native fonts/typography: explicit font roster and fallback diagnostics.
- B.4 colors/surfaces: light/dark, solid/gradient orientation.
- B.5 typed lengths/reader adjustments: fixed root rem reference, text size
  scales once; layout does not scale implicitly, explicit geometry policy.
- B.6 compound rendering: lists, tables, quotes, markers and rich conservation.
- B.7 integrated native evidence and per-property support matrix, regression,
  iOS SDK floor and exact source qualification. NR09C interaction and
  accessibility, NR09D actual cross-renderer parity remain separate.

No app dependency, token/default resolver duplication, implicit font or
resource authority, CSS/Typst execution in native rendering, donor
mutation, merge, publication or ViewMarkdown integration. NR07C parked.
