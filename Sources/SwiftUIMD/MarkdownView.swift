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
    /// Non-nil for the explicit prepared-document initializer. Source-driven
    /// views manage their changing presentation inside a persistent session.
    public let document: NativeMarkdownDocument?
    /// NR09B.7c.3: the source-driven request, nil for a prepared document.
    let semanticRequest: Result<SemanticMarkdownRequest, any Error>?
    private let source: String
    private let layout: MarkdownLayoutMode
    private let codeHighlighting: NativeCodeHighlightOptions?
    @State private var codeSession = NativeCodeHighlightSession()

    public init(document: NativeMarkdownDocument, layout: MarkdownLayoutMode = .eager,
                codeHighlighting: NativeCodeHighlightOptions? = nil) {
        self.document = document
        self.semanticRequest = nil
        self.source = ""
        self.layout = layout
        self.codeHighlighting = codeHighlighting
    }

    /// Source-driven semantic presentation. Without `style`, the embedded
    /// canonical default resolved theme is used; the color mode follows
    /// the environment's color scheme. Only `markdownV2` is admitted.
    public init(markdown: String, configuration: MarkdownConfiguration = .gfm,
                style: SemanticStyleSnapshot? = nil,
                adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init(),
                layout: MarkdownLayoutMode = .eager,
                mathRecognition: MarkdownMathRecognition = .disabled,
                codeHighlighting: NativeCodeHighlightOptions? = nil) {
        self.document = nil
        self.semanticRequest = NativeSemanticSourceRequest.make(markdown: markdown,
            configuration: configuration, mathRecognition: mathRecognition, style: style,
            adjustments: adjustments)
        self.source = markdown
        self.layout = layout
        self.codeHighlighting = codeHighlighting
    }

    public var body: some View {
        if let document {
            PreparedMarkdownContent(document: document, layout: layout, codeHighlighting: codeHighlighting,
                                    codeSession: codeSession)
        } else if let semanticRequest {
            NativeSemanticSourceContent(request: semanticRequest, layout: layout,
                highlighting: codeHighlighting, richProvider: nil, mathPointSize: 0, source: source)
        }
    }
}

@MainActor
struct PreparedMarkdownContent: View {
    let document: NativeMarkdownDocument
    let layout: MarkdownLayoutMode
    let codeHighlighting: NativeCodeHighlightOptions?
    let codeSession: NativeCodeHighlightSession

    var body: some View {
        NativeImageResolvedContent(document: document) {
            highlightedContent
        }
    }

    @ViewBuilder
    private var highlightedContent: some View {
        if let options = codeHighlighting {
            NativeCodeHighlightedContent(document: document, options: options, session: codeSession,
                content: MarkdownDocumentContent(document: document, layout: layout))
        } else {
            MarkdownDocumentContent(document: document, layout: layout)
        }
    }
}

private struct MarkdownDocumentContent: View {
    let document: NativeMarkdownDocument
    let layout: MarkdownLayoutMode

    var body: some View {
        Group {
            switch layout {
            case .eager:
                NativeBlockSequenceView(placements: document.placements)
            case .lazy:
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(document.placements) { placement in
                        MarkdownBlockView(block: placement.block)
                            .padding(.top, CGFloat(placement.gapBefore))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .textSelection(.disabled)
    }
}

/// External sibling spacing belongs to the composing container.
public struct MarkdownBlockView: View {
    public let block: NativeMarkdownBlock

    public init(block: NativeMarkdownBlock) { self.block = block }

    public var body: some View {
        Group {
            switch block.content {
            case .paragraph(let text):
                ParagraphView(text: text)
            case .heading(let level, let text):
                HeadingView(level: level, text: text)
            case .code(let code):
                NativeRichCodeView(id: block.id, code: code)
            case .mathDisplay(let math):
                NativeRichMathBlockView(id: block.id, math: math)
            case .thematicBreak(let ink):
                ThematicBreakView(ink: ink)
            case .quote(let quote):
                NativeQuoteView(quote: quote)
            case .list(let list):
                NativeListView(list: list)
            case .table(let table):
                NativeTableView(table: table)
            case .deferred(let value):
                DeferredBlockView(value: value)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.disabled)
    }
}

/// Shared flat sequence composition for documents and nested containers.
struct NativeBlockSequenceView: View {
    let placements: [NativeBlockPlacement]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(placements) { placement in
                MarkdownBlockView(block: placement.block)
                    .padding(.top, CGFloat(placement.gapBefore))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
