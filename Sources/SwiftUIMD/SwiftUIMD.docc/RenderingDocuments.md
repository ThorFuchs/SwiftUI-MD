# Rendering documents

Show Markdown with the native views.

## Overview

### From source

``MarkdownView`` owns a persistent preparation session for its SwiftUI identity. It prepares exact source bytes once per revision, outside the view body, and re-prepares the native layout when the style, colour scheme or width changes. The host owns the scroll container and outer padding. For long documents inside a host `ScrollView`, pass ``MarkdownLayoutMode/lazy``.

### From a prepared document

A host that already prepares its documents, such as an editor, passes the `PreparedMarkdownDocument` itself with `MarkdownView(document:)`. The view never parses it again. The revision derives from the content, so every view of identical input shares one semantic plan; only the width-specific layout is per view. The Markdown string initializer is the convenience path that prepares the source first.

A prepared document never shows a preparation phase: the view presents it in the update that learns its container width. Special content shows its readable source until its artwork arrives.

### One block at a time

`MarkdownView(block:in:)` renders one top-level block of a prepared document, so a host can split a long document into many views, for example rows of a `LazyVStack`. Each block view keeps the document's context (revision, endnote numbering, reference definitions), shares the document's semantic plan and prepares only its own block's layout and artwork.

### Rich artwork, images and code

``NativeRichMarkdownView`` adds rich artwork through a host-supplied ``NativeRichArtifactProvider``. Images draw only from bytes the host admitted in ``NativeImageResources``; code is highlighted only through explicit ``NativeCodeHighlightOptions``. Nothing is loaded or executed implicitly. Which typed sources count as special content (formulas, `math` and `mermaid` fences) is one explicit admission table, chosen with `markdownSpecialContentAdmission(_:)`; a fence no rule names stays a code block.

Artwork engines are registered in a ``MarkdownEngineCatalog`` and chosen with `markdownEngineCatalog(_:)`. A catalog holds factories, not engines: an engine starts once per process and identity when a document first contains one of its kinds, serves every document and view, and is released when no view uses it. Its results are shared across documents and views. Engines of different kinds run concurrently, so a slow diagram does not hold back a formula. An explicit ``NativeRichArtifactProvider`` takes precedence over the catalog.

A catalog can also hold one annotation engine, a `MarkdownAnnotationEngineRegistration` that highlights code. It starts only for a document with code, and one analysis per document is shared by all its views. An explicit ``NativeCodeHighlightOptions`` provider takes precedence. The optional adapters provide registrations: `swiftMathEngine` (formulas), `mermaidDiagrams` (Mermaid) and `swiftHighlight` (code).

The views prepare the native layout themselves. Measurement, placement and drawing are internal to the package and can change without affecting hosts.

### Links

Pass a ``NativeLinkAuthority`` to admit links. Admission is decided at preparation, once per revision; activation reaches only the authority, never the system. Refused and invalid destinations stay visible as inert text. A ``NativeDocumentNavigator`` receives in-document navigation requests, such as an endnote reference and its backlink.

### Layout model

Block spacing follows the donor's CSS box model: adjacent sibling spacing collapses to the larger value, the root edges belong to the host, and text lines occupy full line boxes. The rendering is not a pixel-identical copy of View Markdown.
