// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftUIMDCore

/// NR09B.7b.4: value identity of one semantic source presentation. The
/// snapshot equality covers the complete admitted style. Width, appearance
/// and host bindings are presentation inputs, not parse keys.
public struct SemanticMarkdownRequest: Equatable, Sendable {
    public let source: MarkdownSourceRequest
    public let style: SemanticStyleSnapshot
    public let adjustments: SemanticStyleContract.ReaderThemeAdjustments

    public init(source: MarkdownSourceRequest, style: SemanticStyleSnapshot,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init()) {
        self.source = source
        self.style = style
        self.adjustments = adjustments
    }
}

/// One immutable, revision-consistent presentation: the width-specific
/// preparation plus the bindings admitted for exactly that preparation.
@MainActor
struct NativeSemanticPresentation {
    let display: PreparedDisplayDocument
    let plan: SemanticCompoundCompositionPlan
    let preparation: NativeSemanticDocumentPreparation
    let codeHighlights: NativeSemanticCodeHighlights?
    let richArtwork: NativeSemanticRichArtwork?
    let images: NativeSemanticImages?
}

/// Every value that selects what is shown. Provider and catalog identities
/// are object identities; the providers themselves are passed to `load`.
struct NativeSemanticPresentationInputs: Equatable {
    let request: SemanticMarkdownRequest
    let mode: SemanticStyleContract.ResolvedThemeColorMode
    /// Whole points; the container measures and rounds.
    let width: Double
    let imageCatalog: UUID?
    let highlightProvider: ObjectIdentifier?
    let codeTheme: NativeCodeTheme?
    let richProvider: ObjectIdentifier?
    let mathPointSize: Double

    /// Inputs that make a previous result wrong rather than merely
    /// provisional (another width or binding set stays readable meanwhile).
    func sameDocument(as other: Self) -> Bool {
        request == other.request && mode == other.mode
    }
}

enum NativeSemanticPresentationPhase {
    case idle
    case loading
    case ready(NativeSemanticPresentation)
    case failed(String)
}

struct NativeSemanticSessionStatistics: Equatable {
    let planBuilds: Int
    let nativePreparations: Int
    let analysisAttempts: Int
    let renderRequests: Int
    let staleDiscards: Int
}

/// Main-actor publication of the semantic pipeline. Portable preparation
/// runs on the shared cache actor. Each layer is cached by its own key:
/// document (source), plan (document + style + appearance), images
/// (revision + catalog), highlight analysis (revision + provider), rich
/// resolutions (revision + appearance + point size + provider) and native
/// preparation (plan + width + inline attachment set). An obsolete
/// generation never publishes.
@Observable @MainActor
final class NativeSemanticDocumentSession {
    private(set) var phase: NativeSemanticPresentationPhase = .idle
    @ObservationIgnored private var current: NativeSemanticPresentationInputs?
    @ObservationIgnored private let prepareSource:
        @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument
    @ObservationIgnored private var generation = UUID()

    @ObservationIgnored private var display: (source: MarkdownSourceRequest, value: PreparedDisplayDocument)?
    @ObservationIgnored private var plan: (key: PlanKey, value: SemanticCompoundCompositionPlan)?
    @ObservationIgnored private var images: (key: ImageKey, value: NativeSemanticImages)?
    @ObservationIgnored private var analysis: (key: AnalysisKey, value: PreparedCodeHighlights)?
    @ObservationIgnored private var rich: (key: RichKey, value: [PreparedNodeID: NativeRichResolution])?
    @ObservationIgnored private var native: (key: NativeKey, value: NativeSemanticDocumentPreparation)?

    @ObservationIgnored private var planBuilds = 0
    @ObservationIgnored private var nativePreparations = 0
    @ObservationIgnored private var analysisAttempts = 0
    @ObservationIgnored private var renderRequests = 0
    @ObservationIgnored private var staleDiscards = 0

    private struct PlanKey: Equatable {
        let revision: UUID
        let style: SemanticStyleSnapshot
        let adjustments: SemanticStyleContract.ReaderThemeAdjustments
        let mode: SemanticStyleContract.ResolvedThemeColorMode
    }
    private struct ImageKey: Equatable { let revision: UUID; let catalog: UUID }
    private struct AnalysisKey: Equatable { let revision: UUID; let provider: ObjectIdentifier }
    private struct RichKey: Equatable {
        let revision: UUID
        let appearance: RichArtifactAppearance
        let mathPointSize: Double
        let provider: ObjectIdentifier
    }
    private struct NativeKey: Equatable {
        let plan: PlanKey
        let width: Double
        let attachments: Set<PreparedNodeID>
    }

    init(cache: MarkdownPreparationCache = .init()) {
        prepareSource = { request in try await cache.prepare(request) }
    }

    // Test seam: deterministic delay/failure without a sleeping race.
    init(prepare: @escaping @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument) {
        prepareSource = prepare
    }

    /// Another document or appearance never shows the old result.
    func phase(for inputs: NativeSemanticPresentationInputs) -> NativeSemanticPresentationPhase {
        guard let current, current.sameDocument(as: inputs) else { return .loading }
        return phase
    }

    func statistics() -> NativeSemanticSessionStatistics {
        .init(planBuilds: planBuilds, nativePreparations: nativePreparations,
            analysisAttempts: analysisAttempts, renderRequests: renderRequests,
            staleDiscards: staleDiscards)
    }

    func load(_ inputs: NativeSemanticPresentationInputs, resources: NativeImageResources?,
        highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?) async {
        // NR09B.7b.4 RED scaffold: the source is prepared, but the semantic
        // pipeline is not yet connected and never publishes a presentation.
        current = inputs
        _ = try? await prepareSource(inputs.request.source)
        phase = .failed("Semantic presentation session not yet available")
    }
}
