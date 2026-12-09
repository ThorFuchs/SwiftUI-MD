# ``SwiftUIMDCore``

Portable, immutable preparation of GitHub Flavored Markdown documents for native rendering.

## Overview

SwiftUIMDCore turns Markdown source into revision-scoped, immutable values that a native renderer projects without parsing again. SwiftGFM owns the Markdown semantics; this module adds display projections, a semantic style contract and the plans a renderer consumes. It has no UI dependency and runs on Linux and Apple platforms.

```swift
import SwiftUIMDCore

let document = try MarkdownPreparer().prepare("# Hello\n\n**Native** Markdown.")
let display = PreparedDisplayDocument(document)
let selection = try SemanticStyleSelection.canonicalDefault(mode: .light)
let plan = SemanticCompoundCompositionPlan.prepare(display, selection: selection)
```

Preparation never fetches resources, executes code or opens links. Unsupported content stays visible, and the source is conserved.

## Topics

### Essentials

- <doc:PreparingDocuments>
- ``MarkdownPreparer``
- ``PreparedMarkdownDocument``
- ``PreparedDisplayDocument``
- ``MarkdownPreparationCache``

### Semantic style

- ``SemanticStyleSnapshot``
- ``SemanticStyleSelection``
- ``SemanticStyleContract``
- ``SemanticCompoundCompositionPlan``

### Accessibility

- ``SemanticAccessibilityStrings``
