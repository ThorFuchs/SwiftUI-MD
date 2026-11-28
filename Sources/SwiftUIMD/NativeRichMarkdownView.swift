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
    @ObservationIgnored private var generation = UUID()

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
        await native.load(key.markdown)
        guard generation == token, !Task.isCancelled,
              case .ready(let document) = native.phase(for: key.markdown) else { return }
        revision = document.revision
        var retainedBytes = 0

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
                retainedBytes += art.pdf.count
                results[occurrence.id] = .ready(art)
            } catch {
                guard generation == token, !Task.isCancelled, !(error is CancellationError) else { return }
                results[occurrence.id] = .failed(occurrence.source, String(String(describing: error).prefix(500)))
            }
        }
    }
}

/// Optional source-driven rich document. The same native preparation and
/// block views are used; only the explicitly supplied producer may generate
/// artwork. Width/layout changes are not producer keys.
@MainActor
public struct NativeRichMarkdownView: View {
    private let request: NativeMarkdownRequest
    private let provider: any NativeRichArtifactProvider
    private let mathPointSize: Double
    private let layout: MarkdownLayoutMode
    @Environment(\.colorScheme) private var colorScheme
    @State private var session = NativeRichDocumentSession()

    public init(markdown: String, provider: any NativeRichArtifactProvider,
                configuration: MarkdownConfiguration = .gfm,
                style: NativeMarkdownStyle = .editorial, mathPointSize: Double = 18,
                layout: MarkdownLayoutMode = .eager) {
        self.request = .init(source: .init(markdown, configuration: configuration), style: style)
        self.provider = provider
        self.mathPointSize = mathPointSize.isFinite ? mathPointSize : 0
        self.layout = layout
    }

    public var body: some View {
        let key = RichDocumentIdentity(markdown: request,
                                       appearance: colorScheme == .dark ? .dark : .light,
                                       mathPointSize: mathPointSize, provider: ObjectIdentifier(provider))
        Group {
            switch session.native.phase(for: request) {
            case .idle, .loading:
                ProgressView("Preparing Markdown…")
            case .failed(let reason):
                VStack(alignment: .leading) {
                    Text("Markdown preparation failed")
                    Text(verbatim: reason).font(.caption)
                }
            case .ready(let document):
                MarkdownView(document: document, layout: layout)
                    .nativeRichArtifacts(session.bindings(for: key, revision: document.revision))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: key) { await session.load(key, provider: provider) }
    }
}
