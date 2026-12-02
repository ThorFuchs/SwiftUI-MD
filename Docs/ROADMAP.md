# Native rendering waves

| Wave | Bounded outcome |
| --- | --- |
| NR00 | Architecture, package ownership, semantic contract and CI baseline |
| NR01 | Exhaustive SwiftGFM AST-to-IR projection and portable qualification |
| NR02 | Contiguous native inline text, native SwiftUI target and small specimen |
| NR03 | Standard native block views and explicit spacing |
| NR04 | Nested lists/tasks/quotes and native tables |
| NR05 | Preparation lifecycle, exact cache keys, large documents and invalidation |
| NR06 | Baseline-aware native attachment layout |
| NR07A | Optional Swift-KaTeX/Swift-Mermaid PDF providers and native artifact bridge |
| NR07B.1 | Typed SwiftGFM math recognition |
| NR07B.2 | Source-driven math IR, native occurrence bindings and provider lifecycle |
| NR07C | DEFERRED: optional Swift Math Engine provider switch; non-blocking for NR07D/NR08/NR09 |
| NR07D | Close transitional mathematical reading profile with real production session and current iOS SDK compile-floor evidence |
| NR08A | Optional portable Swift-Highlight analysis and exact-text scoped runs |
| NR08B | Native code-block style projection and lifecycle integration |
| NR08C | Host-admitted images and responsive diagram presentation |
| NR08D | Rich-document regression and platform qualification |
| NR09A | Versioned canonical resolved-style transfer and property admission |
| NR09B | Native semantic style projection and context-preserving typography/layout |
| NR09C | Authorized links, accessibility and host interaction |
| NR09D | Cross-renderer semantic style qualification |
| NR10 | Public API, DocC, examples, platform matrix and release qualification |

NR01 exact candidate passed the hosted Linux/macOS gate (12/12 each); NR02 exact candidate passed the hosted gate (21/21 macOS, 17/17 Linux) including actual native inline layout evidence; NR03 exact candidate passed the hosted gate (30/30 macOS, 22/22 Linux) with native document and spacing evidence; NR04 exact candidate passed the hosted gate (42/42 macOS, 28/28 Linux), scoped to the pinned producer (documented quoted nested task-list limitation); NR05 exact candidate passed the hosted gate (56/56 macOS, 35/35 Linux) with cache lifecycle witnesses; NR06 passed the exact local macOS gate (65/65; full hosted/Linux matrix HOLD); NR07A passed local macOS (74 root + 4 adapter) and iOS SDK compile/floor qualification; NR07B.1 producer CI/CodeQL jobs passed on the exact candidate; NR07B.2 exact candidate passed independent local macOS review (84 root + 5 adapter); raw inventory-checker HOLD retained and resolved by exact name reconciliation. NR07C is explicitly parked by owner direction. NR07D exact candidate 6fb317ed passed the transitional functional macOS + iOS SDK gate (84 root + 6 adapter, both SDK builds and verified floor). NR07 functional closure admitted; NR07C remains deferred. NR08A is the initial portable highlighting candidate; NR08B stacks native style projection and lifecycle on it. Both are pending combined qualification. NR09 remains a separate semantic style and interaction wave. See [NR02 contract](NR02-NATIVE-INLINE-TEXT.md) and [NR03 contract](NR03-NATIVE-BLOCK-RENDERING.md) and [NR04 contract](NR04-NATIVE-COMPOUND-BLOCKS.md) and [NR05 contract](NR05-PREPARATION-LIFECYCLE.md) and [NR06 contract](NR06-NATIVE-ATTACHMENTS.md) and [NR07A contract](NR07A-TRANSITIONAL-RICH-ARTIFACTS.md) and [NR07B.2 contract](NR07B2-SOURCE-DRIVEN-MATH.md). See [NR07D acceptance contract](NR07D-TRANSITIONAL-CLOSURE.md). Later waves remain separate implementation and acceptance slices. No custom rendered character-selection engine. Editor, structural selection, editing transactions and View Markdown integration are separate tracks. Each wave requires exact-source test receipts, scoped acceptance and separate merge approval.

[NR07D independent acceptance](https://github.com/ThorFuchs/SwiftUI-MD/pull/9#issuecomment-7245729745). [NR08A contract](NR08A-CODE-HIGHLIGHT-PROJECTION.md). [NR08B contract](NR08B-NATIVE-CODE-RENDERING.md). NR08A/B combined qualification is pending; NR08C is a separate stacked candidate for host-admitted images and diagram layout. [NR08C contract](NR08C-IMAGES-AND-DIAGRAMS.md). NR08D is a qualification-only integrated consumer candidate, stacked on NR08C without changing production sources or pins. [NR08D contract](NR08D-INTEGRATED-RICH-DOCUMENTS.md). NR08A/B/C/D acceptance remains pending exact-source evidence; any preceding repair must be explicitly reconciled. NR09 remains a separate style and interaction slice. No release admission.

NR08 functional closure accepted at ae307893ae9fdb150bb7ced57041277480f27116: 110 macOS + 55 Linux portable, four iOS Simulator SDK builds. [Evidence](https://github.com/ThorFuchs/SwiftUI-MD/pull/13#issuecomment-7255271415). NR09A takes the actual ViewMarkdown TB01F3B.3 draft as canonical resolved vocabulary (20 v1 / 31 v2 core / 38 catalog); no independent token resolution, no app dependency. [NR09A contract](NR09A-SEMANTIC-STYLE-CONTRACT.md). Native style projection and cross-renderer qualification remain separate.

## Native Pagination (NP) — future architecture track

Owner direction, 2026-12-02: preserve a block-owned fragmentation capability as an architectural extension point. The first native reader release remains continuous and read-only; it does not require pagination or splitting any block. Do not delay NR09B/C/D or NR10 for NP implementation. The [NP00 fragmentation contract](NP00-BLOCK-FRAGMENTATION-CONTRACT.md) establishes the intended ownership boundary now; public Swift API and implementation are deferred until their own gates. Existing native views remain independent of pages and can initially be adapted as atomic blocks.

| Wave | Bounded outcome and exit evidence |
| --- | --- |
| NP00 | Architecture contract: block-owned legal break opportunities, measurement/continuation identity, ordered placement, atomic default; no runtime changes |
| NP01 | Exact native measurement adapter and bounded immutable receipts at proposed content width; actual measure/render agreement for existing blocks and rich fallbacks |
| NP02 | Portable atomic ordered packing with deterministic progress, explicit oversized-block refusal, fixed page geometry and conservation/property tests |
| NP03 | Native Fragmentainer and Paged Native Reader using the existing block renderer; no new Markdown parser or dependence on HTML/Typst for pagination |
| NP04 | Explicit boundary policy, forced/avoided breaks, keep-with-next, page-edge spacing and decoration; documented conflict/relaxation policy |
| NP05 | Opt-in block-specific internal fragmentation, admitted incrementally: list item / quote child / endnote boundaries, code lines, table rows and header repetition, paragraph line fragments only after actual text-layout proof |
| NP06 | Optional native PDF projection from an admitted immutable page layout; independent print/export, font and geometry qualification |
| NP07 | Incremental measurement/repagination from earliest invalidated page, subject to exact identity and suffix-convergence witnesses; coordinate with separate editor track |

NP00 is a design decision, not a feature claim. NP01–NP07 require their own exact-source RED/GREEN and acceptance. The application remains free to choose Continuous HTML, Continuous Native, Paged Typst or a future Paged Native projection; a shared semantic/style contract is the goal, not a promise of pixel-identical rendering. Shared producer dependency admission for the application is separate. NP must preserve the Swift 6.4 / macOS 15 / iOS 18 policy wherever technically feasible and must not silently introduce a higher floor.
