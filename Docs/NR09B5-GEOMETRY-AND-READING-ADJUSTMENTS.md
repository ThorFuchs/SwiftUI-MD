# NR09B.5 — geometry and reading adjustments

## Intake: B.4b accepted

Exact accepted GREEN 60a2f19e8dc47a54aabb95a87aad7fa42e67e90b, tree
588bf2e389611a54f58cf3bf9e50386f214a14e4. Owner Apple archive SHA-256
d87ea795b4b1c6d2ee1252b0f3d8d4b6e651ecbf7c94735fba4c8024aaf26da5.
65/65 manifest payloads; 75 portable + 57 native + 11 donor methods
passed, all 16 qualification steps exit zero, 30 PNGs decoded and
nine new paint originals independently inspected. Both modes 664x72
wide / 214x168 narrow; solid, horizontal/reverse and noncardinal
gradient sampling PASS; prior six named font families conserved.
Linux job 141529017922: 75 root + 4 highlight + 11 donor = 90 PASS;
hosted Apple remains toolchain HOLD. Apple RED2 archive remains
owner-reported/unverified, not retroactively accepted. GREEN has its
own independently accepted evidence. See PR #15 acceptance comment
7264494360. Scope remains opt-in typography/paint, not full document
integration, iOS, or cross-renderer parity. NR09B-C01 remains open.

## B.5a RED: logical reading geometry

Start with three typed logical channels: reading width/leading/paragraph
spacing, effective contextual leading, and local block before/after
requests. No native frame, point conversion, line measurement or
layout changes yet. Reuse the admitted canonical snapshot and window
adjustments; no theme/token resolver or parsing.

- The root reference is the existing canonical 16 logical pixels.
  Convert rem layout lengths once at this fixed reference, never scale
  them by textPercent. Preserve zero overrides. Reading default measure
  comes from the selected mode's reading layout. Window narrow/standard/
  wide retain 52/68/84 zero-glyph-advance units, not fixed pixel widths
  or guaranteed characters per line. Native font measurement is B.5b.
- Reading leading uses selected mode layout or explicit window override.
  Effective text leading is a unitless ratio, NOT SwiftUI lineSpacing.
  Ordered ancestor traversal, body as root, no paper or repeated body.
  Heading default 1.2 (pinned MarkdownStyleBaseline), explicit heading
  leading takes precedence. Window override applies to body, paragraph,
  quote, ordinary/task list item, not heading-specific leading. A direct
  paragraph of quote/list/task adopts its parent's already resolved
  leading only when that parent has an explicit leading declaration or
  applicable window override. Deeper descendants may set their own.
  V1 structural task uses listItem base; v2 uses same-element explicit
  task overlay on listItem. This is a proposed native layout policy
  extending the existing text overlay; CSS differences remain explicit
  under NR09B-C01. Do not infer computed WebKit parity. Record owner
  (role, heading baseline, or window adjustment).
- Role-local block spacing only for admitted headings, paragraph, quote,
  code, list containers and v2 table/thematic break. Canonical baseline:
  h1 0/24, h2 32/9.6, h3..6 24/12; paragraph/quote 0/paragraphSpacing;
  pre 0/paragraphSpacing; list 0/paragraphSpacing; table
  0/paragraphSpacing. Explicit permitted before/after win; v2 thematic
  break already requires explicit before/after. Inactive/reserved and
  nonapplicable roles return nil, not fabricated zero geometry. These
  are local requests, not collapsed margins, first/last item trimming,
  or sibling placements. List itemSpacing/markerPosition/indent,
  paragraph first-line indent/alignment, table measure/cell geometry,
  code overflow and nested placement require subsequent focused gates.

Four new portable methods deliberately fail against nil-returning
scaffolds; expect 75 existing passes and four new assertion failures
on Linux, no compiler errors. Previous inventory checker retained
until GREEN. GREEN must include pinned donor emission witnesses for
the adjustment/spacing rules and independently reconcile exact method
inventory. Preserve font/paint and all existing tests and pins.

## Later B.5 and B.6 gates

After B.5a portable GREEN, qualify native width using measured actual
zero-glyph advance for the selected font; native line-height/leading
policy needs measured baseline distances and diagnostics for limitations,
not a direct multiplication of SwiftUI lineSpacing by a CSS ratio.
Keep source/occurrence identity, exact selection, text bytes, inert
links and prepared attachment geometry. Alignment and indentation,
remaining local layout and full compound placement will be implemented
in subsequent scoped RED/GREEN steps. No automatic app integration,
dependency repin, donor change, merge, or release.


## B.5a RED1 compile HOLD / RED2 repair

Exact RED1 3ef6b359d81a314c8d0991545e8948d2f998c2f1, tree
d164a5083c7fb06900b469145197ad26348118ee, direct accepted B.4b GREEN parent.
Linux job 141537764661, Swift 6.4.3: toolchain and dependency resolution
passed; test compilation failed before any method started.
SemanticGeometryProjectionTests.swift:46:83: argument 'before' must
precede argument 'measure'. Hosted Apple job 141537764444 held at
Swift 6.1.2 toolchain preflight. No compiled RED or regression inference.

RED2 changes only the named-argument order in the table fixture to
match the canonical ResolvedRoleLayout initializer. Both values,
all four method identities, every assertion and production scaffold
remain identical. No prior tests, inventory checker, dependencies,
donor sources or native renderer changed. Require exact RED2 Linux
execution: 79 starts, 75 prior passes, precisely four expected
scaffold assertion failures, no unaccounted methods. A compiler
failure is HOLD, not RED. GREEN still gated on observed RED.


## B.5a RED2 observed / GREEN candidate

Exact RED2 ffd48e1dd307585fee7cd5f9d86f9927b0f0ee70, tree
5cceb5a93c6627d25a44d063097c6ce108aa4ef6. Linux job 141540449902:
Swift 6.4.3, build 29.07s, 79 unique starts, 75 previous passes,
exactly four new scaffold assertion failures, no missing or duplicate
starts, 0.959s. Hosted Apple job 141540450151 preflight HOLD.
Portable RED independently accepted. Downstream highlight/donor skipped.

GREEN implements the three typed channels without native layout changes.
Fixed px/rem lengths use the canonical 16px root reference, independent
of textPercent. Width adjustments preserve zero-glyph units. Effective
leading tracks applicable local declarations and the already resolved
direct parent; no descendant paragraph inherits a distant override as
a direct parent rule. Task leading extends the agreed same-element
native overlay; explicit task > list base, absent v1 task cannot grant
new properties. Heading default 1.2 and local spacing defaults mirror
the pinned donor baseline and final pre/list/table rules. Explicit zero
survives. No actual line height, glyph metric, margin collapse,
indentation, alignment, table placement or document integration claim.

All four RED methods and all earlier root/native methods unchanged.
Two actual pinned donor declaration witnesses cover both modes/profiles,
85/100/135 text zoom, all four width/leading choices, local spacing
and zero overrides, absent direct-parent leading, explicit active task
leading and heading-local defaults. These are declaration and logical
value witnesses, not measured CSS or Apple geometry. Exact inventory
79 portable, 57 Apple-only, 13 donor; GREEN execution pending.
NR09B-C01, the unreviewed prior Apple RED2 archive, and full compound/
document/iOS/renderer qualification remain open. No dependency,
canonical donor source, native renderer, merge, release or app changes.
