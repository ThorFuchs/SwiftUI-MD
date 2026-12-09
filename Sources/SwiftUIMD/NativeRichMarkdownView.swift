// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftGFM
import SwiftUIMDCore

struct RichDocumentIdentity: Equatable {
    let markdown: NativeMarkdownRequest
    let appearance: RichArtifactAppearance
    let mathPointSize: Double
    let provider: ObjectIdentifier
}

@Observable @MainActor
final class NativeRichDocumentSession {
    let native = MarkdownPresentationSession()
    private var active: RichDocumentIdentity?
    private var revision: UUID?
    private var results: [PreparedNodeID: NativeRichResolution] = [:]
    private var inlinePresentation: NativeInlineMathPresentation?
    @ObservationIgnored private var inlineTexts: [UUID: NativeInlineText] = [:]
    @ObservationIgnored private var generation = UUID()

    func inlineBindings(for key: RichDocumentIdentity, revision requestedRevision: UUID) -> NativeInlineMathPresentation? {
        guard active == key, revision == requestedRevision else { return nil }
        return inlinePresentation
    }

    func bindings(for key: RichDocumentIdentity, revision requestedRevision: UUID) -> [PreparedNodeID: NativeRichResolution] {
        guard active == key, revision == requestedRevision else { return [:] }
        return results
    }

    func load(_ key: RichDocumentIdentity, provider: any NativeRichArtifactProvider) async {
        guard !Task.isCancelled, key.provider == ObjectIdentifier(provider) else { return }
        let token = UUID()
        generation = token
        active = key
        revision = nil
        results = [:]
        inlineTexts = [:]
        inlinePresentation = nil
        await native.load(key.markdown)
        guard generation == token, !Task.isCancelled,
              case .ready(let document) = native.phase(for: key.markdown) else { return }
        revision = document.revision
        var retainedBytes = 0
        let plansByOccurrence = Dictionary(uniqueKeysWithValues: document.richInlinePlans.flatMap { plan in
            plan.occurrences.map { ($0.id, plan) }
        })

        // A sequential, bounded producer batch. Ordinary native content
        // remains visible throughout, including the literal fallback.
        for occurrence in document.richOccurrences.prefix(32) {
            guard generation == token, !Task.isCancelled else { return }
            guard let request = RichArtifactRequest(content: occurrence.source,
                    appearance: key.appearance, mathPointSize: key.mathPointSize) else {
                results[occurrence.id] = .failed(occurrence.source, "Rich artifact request exceeds the admitted profile.")
                continue
            }
            do {
                let art = try await provider.render(request)
                guard generation == token, !Task.isCancelled else { return }
                guard art.request == request else { throw RichArtifactError.invalidArtwork }
                guard retainedBytes + art.pdf.count <= 32 * 1024 * 1024 else {
                    results[occurrence.id] = .failed(occurrence.source, "Document artwork budget exceeded.")
                    continue
                }
                if request.content.kind == .mathInline {
                    guard art.inlineMetrics != nil, let plan = plansByOccurrence[occurrence.id],
                          let run = plan.projection.runs.first(where: { $0.id == occurrence.id }),
                          let formula = run.formula, !formula.fallback.isEmpty,
                          formula.fallback.utf8.count <= 4096 else {
                        throw RichArtifactError.invalidInlineMetrics
                    }
                }
                retainedBytes += art.pdf.count
                results[occurrence.id] = .ready(art)
                // No suspension after the generation check. Rebuild only the
                // affected native inline sequence, not the document or AST.
                if let plan = plansByOccurrence[occurrence.id],
                   let resolved = plan.resolve(results) {
                    inlineTexts[plan.identity] = resolved
                    inlinePresentation = NativeInlineMathPresentation(texts: inlineTexts)
                }
            } catch {
                guard generation == token, !Task.isCancelled, !(error is CancellationError) else { return }
                results[occurrence.id] = .failed(occurrence.source, String(String(describing: error).prefix(500)))
            }
        }
    }
}

/// Optional source-driven rich document (NR09B.7c.3). The same semantic
/// session and block views are used; only the explicitly supplied producer
/// may generate artwork. Width/layout changes are not producer keys.
@MainActor
public struct NativeRichMarkdownView: View {
    let semanticRequest: Result<SemanticMarkdownRequest, any Error>
    private let source: String
    private let provider: any NativeRichArtifactProvider
    private let mathPointSize: Double
    private let layout: MarkdownLayoutMode
    private let codeHighlighting: NativeCodeHighlightOptions?

    /// Without `style`, the embedded canonical default resolved theme is
    /// used; the color mode follows the environment's color scheme.
    public init(markdown: String, provider: any NativeRichArtifactProvider,
                configuration: MarkdownConfiguration = .gfm,
                style: SemanticStyleSnapshot? = nil,
                adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init(),
                mathPointSize: Double = 18,
                layout: MarkdownLayoutMode = .eager,
                mathRecognition: MarkdownMathRecognition = .enabled,
                codeHighlighting: NativeCodeHighlightOptions? = nil) {
        self.semanticRequest = NativeSemanticSourceRequest.make(markdown: markdown,
            configuration: configuration, mathRecognition: mathRecognition, style: style,
            adjustments: adjustments)
        self.source = markdown
        self.provider = provider
        self.mathPointSize = mathPointSize.isFinite ? mathPointSize : 0
        self.layout = layout
        self.codeHighlighting = codeHighlighting
    }

    public var body: some View {
        NativeSemanticSourceContent(request: semanticRequest, layout: layout,
            highlighting: codeHighlighting, richProvider: provider, mathPointSize: mathPointSize,
            source: source)
    }
}
