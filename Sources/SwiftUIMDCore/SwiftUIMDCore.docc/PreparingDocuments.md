# Preparing documents

Prepare Markdown once, outside view bodies, and reuse the immutable result.

## Overview

``MarkdownPreparer`` parses source with SwiftGFM and returns a ``PreparedMarkdownDocument``: the conserved source, the parser profile and the prepared blocks with revision-scoped identities. ``PreparedDisplayDocument`` adds the display projections a renderer reads.

For repeated requests, ``MarkdownPreparationCache`` keys preparation by exact source bytes, parser profile and math recognition, so identical requests share one parse.

### Choose a style

A ``SemanticStyleSnapshot`` is a validated resolved theme. ``SemanticStyleSnapshot/canonicalDefault()`` is the embedded, donor-verified default. ``SemanticStyleSelection`` picks a colour mode and reader adjustments; only the `markdownV2` profile is admitted.

### Build the composition plan

``SemanticCompoundCompositionPlan/prepare(_:selection:)`` combines the display document and the selection into one plan: block sequences, role contexts, links, images, endnotes and accessibility semantics. A native renderer measures and draws from this plan; it never re-derives style or reparses blocks.

### Revisions

Every prepared value belongs to one revision. A changed source, style, colour mode or width produces a new preparation; values of another revision are refused, never rebound.
