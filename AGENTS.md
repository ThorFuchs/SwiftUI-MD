# SwiftUI-MD engineering contract

- One scoped wave, one branch, reviewable PR. No merge, publication, upstream repin, broad refactor or View Markdown integration without owner authorization.
- Document-first: native read-only rendering is independent of editor state. No WebKit/DOM UI, rendered-character selection engine or filesystem/network resource authority. Block selection and native editable source selection belong to the host editor. Preserve accessibility and explicit link routing.
- SwiftGFM owns GFM semantics; do not introduce another parser, reparse individual blocks for normal display, infer editable byte ranges from backend columns or use XML/HTML as the native IR. Prepared values are immutable and revision-scoped. Unsupported content is visible and source is conserved; do not silently drop it or claim a rendering capability merely because an IR case exists.
- Separate portable preparation from SwiftUI projection, style and resource providers. No parser/expensive compilation in view body. No app-specific dependencies. Keep bounded work and explicit revision/identity checks.
- Native math provider is our Swift Math Engine after exact interface qualification; geometry, ascent/descent and drawing artifact are independent of recognition of Markdown math syntax.
- Textual 0.5.0 is a design reference only. No source copying or dependency adoption. Apache-2.0 repository.
- Run actual tests with pinned dependencies; report environment, exact commit and limitations. Portable pass is not native rendering acceptance. No speculative pass labels. New architecture or feature expansion requires a scoped decision.

- Owner decision: Swift tools 6.4+ is the development baseline (Swift 6 language mode); keep deployment targets separate and as low as verified API requirements allow. Do not raise platform minima merely because a newer toolchain is required. See Docs/PLATFORM-POLICY.md. The nested optional adapter boundary is for dependency isolation, not compiler-version compatibility.

- NR07A owner-approved temporary exception: the nested opt-in SwiftUIMDRich package may use the pinned Swift-KaTeX/Swift-Mermaid offscreen WebKit producers. The root package, visible native document renderer and semantic IR remain WebKit/HTML-free. No automatic dollar-math inference or upstream repin. Keep the adapter qualification separate.

- NR07B.2 owner-authorized consumer draft may use only exact SwiftGFM producer revision a0bb812c82225fe2e2d08c3bc2927e1b9f8f7d9b after successful producer workflow gates. No published-version selection, producer merge, production repin or release authorized. Typed semantic leaves only; include recognition mode in source cache identity. No HTML marker inference or second math grammar. Full native Math Engine remains separately gated.

- NR07D owner decision: complete the existing KaTeX/Mermaid mathematical document profile before NR08/NR09. NR07C native engine switch is parked and does not block these waves. Keep release, immutable dependency selection, platform runtime and security acceptance separate. NR07D is test/evidence/docs only; do not change runtime code or dependency pins without a separately diagnosed and approved repair.

- NR08A: optional portable SwiftUIMDHighlight adapter analyzes only typed explicit code fences with the exact Swift-Highlight 1.1.0 producer. Preserve source bytes and producer scopes; no auto-detection, regex grammar of our own, HTML projection, code execution, or implicit image/resource access. Keep the accepted NR07D root/runtime and rich adapter unchanged. Native styling/lifecycle and host resource admission are separate slices.

- NR08B: provider-neutral scoped code carrier in Core, optional adapter conformance, explicit theme resolution and immutable native AttributedString projection. Preserve actual typed fence admission, code bytes and host code font. Analysis identity = revision + provider instance, native projection additionally theme + native document preparation identity. No implicit highlighting, code execution or image access. No merge or public release. NR08A/B combined qualification required before admitting the new rendering capability.
