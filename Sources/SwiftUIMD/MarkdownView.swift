// SPDX-License-Identifier: Apache-2.0
import SwiftUI

import SwiftGFM
import SwiftUIMDCore

/// The host owns the scroll container, paper, padding and selection.
/// Eager is the previous deterministic offscreen/short-document behavior.
/// Lazy creates only the top-level block views SwiftUI currently needs.
public enum MarkdownLayoutMode: Sendable, Equatable {
    case eager, lazy
}

@MainActor
public struct MarkdownView: View {
    /// NR09B.7c.3: the source-driven semantic request.
    let semanticRequest: Result<SemanticMarkdownRequest, any Error>
    private let source: String
    private let layout: MarkdownLayoutMode
    private let codeHighlighting: NativeCodeHighlightOptions?
    private let links: (any NativeLinkAuthority)?
    private let navigator: (any NativeDocumentNavigator)?

    /// NR10.5 R2b: renders a document the host already prepared, for example
    /// with `MarkdownPreparer` off the main actor when the text changed. The
    /// view never parses; recognition, admission limits and configuration are
    /// the document's own. Its content-derived revision lets every view of
    /// identical input share one semantic plan. Without `style`, the
    /// embedded canonical default resolved theme is used.
    public init(document: PreparedMarkdownDocument,
                style: SemanticStyleSnapshot? = nil,
                adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init(),
                layout: MarkdownLayoutMode = .eager,
                codeHighlighting: NativeCodeHighlightOptions? = nil,
                links: (any NativeLinkAuthority)? = nil,
                navigator: (any NativeDocumentNavigator)? = nil) {
        self.semanticRequest = NativeSemanticSourceRequest.make(document: document, style: style,
            adjustments: adjustments)
        self.source = document.source
        self.layout = layout
        self.codeHighlighting = codeHighlighting
        self.links = links
        self.navigator = navigator
    }

    /// Renders one top-level block of a prepared document, so a host can
    /// split a long document into many views (for example in a lazy list).
    /// The view keeps the document's context: revision, endnote numbering
    /// and reference definitions. Views of the same document share one
    /// semantic plan; each prepares only its own block's layout. A block
    /// that is not a top-level block of `document` is refused visibly.
    public init(block: PreparedBlock, in document: PreparedMarkdownDocument,
                style: SemanticStyleSnapshot? = nil,
                adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init(),
                codeHighlighting: NativeCodeHighlightOptions? = nil,
                links: (any NativeLinkAuthority)? = nil,
                navigator: (any NativeDocumentNavigator)? = nil) {
        self.semanticRequest = NativeSemanticSourceRequest.make(document: document, block: block.id,
            style: style, adjustments: adjustments)
        // A refusal shows the document source; block byte ranges are never
        // inferred from backend positions.
        self.source = document.source
        self.layout = .eager
        self.codeHighlighting = codeHighlighting
        self.links = links
        self.navigator = navigator
    }

    /// Convenience: prepares `markdown` through the session's preparation
    /// cache, outside the view body, then renders it like `init(document:)`.
    /// Without `style`, the embedded canonical default resolved theme is
    /// used; the color mode follows the environment's color scheme. Only
    /// `markdownV2` is admitted. Links stay inert unless a host `links`
    /// authority admits them (NR09C.1); activation reaches only that
    /// authority, never the system.
    public init(markdown: String, configuration: MarkdownConfiguration = .gfm,
                style: SemanticStyleSnapshot? = nil,
                adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init(),
                layout: MarkdownLayoutMode = .eager,
                mathRecognition: MarkdownMathRecognition = .disabled,
                codeHighlighting: NativeCodeHighlightOptions? = nil,
                links: (any NativeLinkAuthority)? = nil,
                navigator: (any NativeDocumentNavigator)? = nil) {
        self.semanticRequest = NativeSemanticSourceRequest.make(markdown: markdown,
            configuration: configuration, mathRecognition: mathRecognition, style: style,
            adjustments: adjustments)
        self.source = markdown
        self.layout = layout
        self.codeHighlighting = codeHighlighting
        self.links = links
        self.navigator = navigator
    }

    public var body: some View {
        NativeSemanticSourceContent(request: semanticRequest, layout: layout,
            highlighting: codeHighlighting, richProvider: nil, mathPointSize: 0, source: source, links: links,
            navigator: navigator)
    }
}
