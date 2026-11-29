# NR09B.3 — native typography

Exact portable context basis 9128d451fdde5e2f3b22da18ea7a1f3fccac71cf
(tree 6687a5a3cbec893a28b45a3407991472f801f504).
Linux job 141368700184: 58 root + 4 highlight + 7 canonical donor
methods passed; exact root and donor inventories matched. Hosted Apple
toolchain preflight HOLD; native context regression is not qualified.
Stack on this portable-accepted context basis, retaining the Apple gate.

## B.3a RED: logical typography

Separate portable computed typography from Apple font availability and
physical geometry. Input is the admitted SemanticStyleSelection and
ordered context path (body as root, no paper, no repeated body).
This is not a general arbitrary-path validation API. Output is a font
roster value, logical font pixels, absolute requested weight and slant.

- Use the canonical 16px root reference for rem. Apply textPercent once
  to the chosen explicit size, never cumulatively down the ancestry.
  No point conversion, dynamic type or display/backing-scale inference.
- Body baseline normal weight/slant and header-cell default bold are
  from the exact pinned donor CSS projector, not a new token resolver.
- For the admitted absolute weights normal/medium/semibold/bold use
  400/500/600/700. For bolder use the CSS relative weight buckets:
  below 350 -> 400, 350 through 549 -> 700, 550 and above -> 900.
  Repeated nested bolder roles must retain computation order. An
  explicit normal resets weight/slant. Do not resolve a relative weight
  solely from the last declaration owner's role.
- Direct paragraph parent overrides are property-specific and inherit
  already-computed parent weight, not a second application of bolder.
  Reuse the context contract rather than changing prior acceptance.
  Task same-element overlay follows NR09B-C01, not a new nested weight
  step. No fabricated WebKit/Typst parity.
- V1 outside-profile inline code has no canonical override; this
  logical result does not remove the existing native fallback styling.
  The reserved image and other nonactive rich roles do not acquire
  properties. Surface, decoration paint, layout and resource authority
  remain separate.
- Keep legacy rendering and the accepted context tests unchanged.

Six new portable Swift Testing methods specify these boundaries.
Deliberately nil-returning scaffolding is RED only; not supported
production typography. Compiled assertion failures are required;
a compilation/toolchain failure is HOLD. Expected Linux root 58 old
passes and six new failures, no existing test change. Exact CI source
and named log verification; downstream jobs may skip on expected RED.

## B.3b GREEN / Apple bridge (subsequent, not implemented here)

After portable RED is observed: implement deterministic typography using
the same contextual step ownership as B.1/B.2; preserve the full
admitted selection and occurrence identity. Differential donor emission
tests for baseline, scale and relative weight. Then explicit native
font roster resolution, named-family availability verification with
system/generic fallbacks and per-role diagnostics; no font downloads.
Define and test native logical point mapping separately (no physical
CSS equivalence assertion). Use the resolved font/size/weight/slant
without reapplying commutative traits. Preserve contiguous text,
literal bytes, inert links, existing rich fallback and attachment
rebinding. No app integration or legacy rendering mutation before
the opt-in path is qualified. Actual Apple SwiftUI attributed runs,
native ink/wrap measurements and unchanged prior regression required.
Do not conflate requested weight with available physical font face.
NR09B-C01 remains open; NR09C/D and release are separate.
