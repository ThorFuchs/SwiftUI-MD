// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import Foundation
import SwiftUI
@testable import SwiftUIMD
@testable import SwiftUIMDCore
import Testing

// NR09B.7c.4: adapter qualification through the production semantic
// session (canonical default style), not the retired legacy renderer.

enum SemanticFixtureError: Error { case notReady(String) }

@MainActor
func semanticPresentation(_ session: NativeSemanticDocumentSession, source: String,
    mathRecognition: MarkdownMathRecognition = .enabled, dark: Bool = false, width: Double,
    resources: NativeImageResources? = nil, highlighting: NativeCodeHighlightOptions? = nil,
    rich: (any NativeRichArtifactProvider)? = nil, mathPointSize: Double = 18
) async throws -> NativeSemanticPresentation {
    let request = SemanticMarkdownRequest(source: .init(source, mathRecognition: mathRecognition),
        style: try .canonicalDefault())
    let inputs = NativeSemanticSourceRequest.inputs(request, colorScheme: dark ? .dark : .light,
        width: width, resources: resources, highlighting: highlighting, richProvider: rich,
        mathPointSize: mathPointSize)
    await session.load(inputs, resources: resources, highlighting: highlighting, richProvider: rich)
    switch session.phase(for: inputs) {
    case .ready(let value): return value
    case .failed(let reason): throw SemanticFixtureError.notReady(reason)
    default: throw SemanticFixtureError.notReady("not ready")
    }
}

/// Root blocks of the actual preparation.
@MainActor
func semanticRoot(_ presentation: NativeSemanticPresentation) -> [NativeSemanticSequenceBlock] {
    presentation.preparation.sequence(presentation.preparation.root)?.blocks ?? []
}

/// First block of an actual quote's retained child sequence.
@MainActor
func semanticQuoteChildren(_ presentation: NativeSemanticPresentation,
    _ block: NativeSemanticSequenceBlock) -> [NativeSemanticSequenceBlock] {
    guard case .quote(let quote) = block.content else { return [] }
    return presentation.preparation.sequence(quote.sequence)?.blocks ?? []
}

func semanticText(_ block: NativeSemanticSequenceBlock?) -> NativeInlineText? {
    guard let block else { return nil }
    switch block.content {
    case .paragraph(let paragraph): return paragraph.vertical.paint.text
    case .heading(let heading): return heading.paint.text
    default: return nil
    }
}

func semanticCode(_ block: NativeSemanticSequenceBlock?) -> NativeSemanticCodeBlockPreparation? {
    guard let block, case .code(let code) = block.content else { return nil }
    return code
}

/// The exact presentation the public source views show.
@MainActor
func semanticView(_ presentation: NativeSemanticPresentation) -> some View {
    NativeSemanticPresentationView(presentation: presentation, layout: .eager)
}
#endif
