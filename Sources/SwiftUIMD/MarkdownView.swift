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

    /// Source-driven semantic presentation. Without `style`, the embedded
    /// canonical default resolved theme is used; the color mode follows
    /// the environment's color scheme. Only `markdownV2` is admitted.
    /// Explicitly prepared documents use `NativeSemanticSequenceView`.
    /// Links stay inert unless a host `links` authority admits them (NR09C.1);
    /// activation reaches only that authority, never the system.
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
