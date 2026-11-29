# NR09B.4 — semantic colors and surfaces

## Intake

Exact accepted B.3b GREEN3 commit 4100e5a2ea320d7f2401cbc341fe7bf16ec0b2a6,
tree 9aa646e8989363967e87cf2b12c93c9beb3abac8.
Apple return SHA-256 590d9085b789851135d62c3f8e1412ca77559fd6a69c5be12965795bf03d49e2:
55 manifest payloads, 67 portable + 52 native + 8 donor methods passed,
all qualification exits zero, 6/6 named families, actual native wrap/ink
receipts (664x83 / 214x229). Linux 67 root + 4 highlight + 8 donor
executions passed. Hosted Apple remains toolchain HOLD. Scope is opt-in
inline font projection, not automatic document rebinding or renderer parity.
NR09B-C01 remains open.

## B.4a RED: portable paint contract

Foreground is inheritable and follows the shared property-level cascade,
including ordered inline roles, explicit immediate parent overrides,
approved task overlay and table row/cell precedence. Preserve declaration
provenance, mode, opaque RGB values and profile activation. Reject the same
invalid body-root/paper paths as typography. A logical inherited color for
an inactive leaf does not authorize overriding the legacy rich fallback.

Surface paint is local to the role, not a text inheritance property:
- Document paper is the selected mode's canonical paper, a special paper
  channel rather than inherited text foreground.
- For active surface-capable roles retain explicit solid or ordered
  two-stop values including the original signed degrees.
- Canonical absent quote/code surfaces use the mode paper/code palette;
  other admitted surface roles have a transparent local paint default.
  Preserve explicit paint vs palette defaults even when RGB matches.
- Distinguish not-applicable, outside-profile and reserved from transparent.
  For roles without a surface property return notApplicable before profile
  checks (paper is the explicit special channel).
- A tableBodyRow surface describes the admitted local odd-row paint value,
  NOT all body rows. Actual alternating rows and cell/row/table compositing
  remain later native layout work. No copying row paint into cell text.
- Reading font scale is not a color or surface adjustment.
- No CSS parsing/execution, token resolution, contrast adaptation, arbitrary
  gradients, native geometry or font changes. No second cascade.

Five independent portable Swift Testing methods specify these boundaries.
Deliberately nil/notApplicable scaffolding is RED only. Expected Linux
67 preceding passes and five named new assertion failures; compile or
toolchain errors are HOLD. Native rendering is unchanged; existing
inventory checker stays exact for B.3b until GREEN expands it.
Actual donor differential emission witnesses and qualified GREEN follow RED.

## B.4b / later native work

After portable RED and GREEN: project actual sRGB colors and supported
surfaces to SwiftUI using the qualified native typography path. Preserve
explicit local paint and ordered gradient stops. Native angle/aspect-ratio
geometry must be specified and witnessed; donor CSS maps zero native
degrees to 90 CSS degrees, not a claim of SwiftUI geometric equivalence.
Qualify light/dark paint, actual pixel sampling and wrap. Text decoration
propagation (explicit none vs inherited underline, mandatory strike) and
rich/inactive fallback limitations must be explicit before B.4 closure.
Keep legacy API behavior and attachment identity; no automatic link or
resource activation. Compound geometry and row/cell surfaces integrate
with B.6/B.7; full parity remains NR09D. No app integration, merge,
publication, release, canonical donor change or dependency repin.
