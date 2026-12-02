// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftUIMDCore

struct CodeAnalysisIdentity: Equatable {
    let revision: UUID
    let provider: ObjectIdentifier
}

struct CodeProjectionIdentity: Equatable {
    let analysis: CodeAnalysisIdentity
    let snapshot: UUID?
    let document: UUID
    let theme: NativeCodeTheme
}

/// One admitted revision/provider analysis, one native theme projection.
/// Keep this session above temporary loading branches to retain analysis on
/// completed style changes. In-flight cancellation may require a retry.
@Observable @MainActor
final class NativeCodeHighlightSession {
    private var active: CodeAnalysisIdentity?
    private var snapshot: UUID?
    private var projected: CodeProjectionIdentity?
    private var presentation: NativeCodeHighlightPresentation?
    @ObservationIgnored private var retainedProvider: (any CodeHighlightProvider)?
    @ObservationIgnored private var analysis: PreparedCodeHighlights?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private(set) var analysisAttempts = 0
    @ObservationIgnored private(set) var projectionBuilds = 0

    func snapshotID(for key: CodeAnalysisIdentity) -> UUID? {
        active == key ? snapshot : nil
    }

    func value(for key: CodeProjectionIdentity) -> NativeCodeHighlightPresentation? {
        guard key.snapshot != nil, key.snapshot == snapshotID(for: key.analysis),
              projected == key else { return nil }
        return presentation
    }

    func analyze(_ key: CodeAnalysisIdentity, document: NativeMarkdownDocument,
                 provider: any CodeHighlightProvider) async {
        guard !Task.isCancelled, key.revision == document.revision,
              key.provider == ObjectIdentifier(provider) else { return }
        if active == key, analysis != nil, retainedProvider === provider { return }
        let token = UUID()
        generation = token
        active = key
        retainedProvider = provider
        snapshot = nil
        analysis = nil
        projected = nil
        presentation = nil
        analysisAttempts += 1
        do {
            let result = try await provider.prepare(document.preparedDisplay)
            guard generation == token, !Task.isCancelled else { return }
            guard let admitted = document.admittedHighlights(result) else { return }
            analysis = admitted
            snapshot = UUID()
        } catch {
            // Literal code remains visible. Do not publish obsolete results
            // or cache failed/cancelled analyses.
            guard generation == token else { return }
        }
    }

    func project(_ key: CodeProjectionIdentity, document: NativeMarkdownDocument) {
        guard !Task.isCancelled, key.document == document.highlightIdentity,
              key.analysis.revision == document.revision,
              let analysis, key.snapshot != nil,
              key.snapshot == snapshotID(for: key.analysis) else { return }
        if projected == key { return }
        let value = document.prepareCodeHighlights(analysis, theme: key.theme)
        guard !Task.isCancelled else { return }
        projectionBuilds += 1
        presentation = value
        projected = key
    }
}

/// Separate task identities keep a completed analysis independent of theme,
/// native style and width. Body only selects a prepared immutable value.
@MainActor
struct NativeCodeHighlightedContent<Content: View>: View {
    let document: NativeMarkdownDocument
    let options: NativeCodeHighlightOptions
    let session: NativeCodeHighlightSession
    let content: Content
    @Environment(\.colorScheme) private var appearance

    var body: some View {
        let analysis = CodeAnalysisIdentity(revision: document.revision,
                                            provider: ObjectIdentifier(options.provider))
        let theme = appearance == .dark ? options.dark : options.light
        let projection = CodeProjectionIdentity(analysis: analysis,
            snapshot: session.snapshotID(for: analysis), document: document.highlightIdentity, theme: theme)
        content
            .nativeCodeHighlights(session.value(for: projection))
            .task(id: analysis) {
                await session.analyze(analysis, document: document, provider: options.provider)
            }
            .task(id: projection) {
                session.project(projection, document: document)
            }
    }
}
