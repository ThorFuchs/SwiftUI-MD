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


## B.4a RED observed / GREEN candidate

Exact RED 6b5baee740cfadbac1400beebe0446a85337bfbc, tree
5aa5907d2780dfbd4809d5a0922e613d69f2f4ea. Linux job 141451682847:
Swift 6.4.3, build 36.62s, 72 starts, 67 previous passes, exactly
five new methods failed with 16 expected scaffold assertions,
no unaccounted starts. Hosted Apple toolchain HOLD; downstream
steps skipped on RED. Portable RED accepted.

GREEN resolves foreground via existing SemanticTextContextDeclarations
owner lookup (including immediate parent overrides and approved task
overlay); the body's explicit foreground, not an auxiliary palette ink,
is authoritative. Local surfaces reuse the snapshot property capability
classification, retain all explicit values without angle conversion,
and use the donor's paper/code defaults and transparent local absence.
The document paper channel remains separate. No second cascade.
No native renderer changes; no actual gradient geometry/compositing
or text-decoration behavior claimed by this portable projection.

All five RED methods and all previous tests unchanged. Two additional
actual canonical donor emission witnesses cover both profiles/modes,
distinct body foreground versus palette ink, ordered color declarations,
direct quote inheritance, explicit-versus-default surfaces with the same
color, pre-code transparency, and v2 odd-row gradient emission and cell
locality. The signed -35 native angle remains unchanged in the portable
value while the donor emits 55 CSS degrees. Not computed WebKit parity.
Updated exact inventories: 72 portable, 52 Apple-only, 10 donor.
GREEN execution pending. B.4b native paint remains a separate gate.
NR09B-C01 and full lifecycle/compound integration remain open.
