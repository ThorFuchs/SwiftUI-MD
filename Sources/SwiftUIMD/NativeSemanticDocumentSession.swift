// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftUIMDCore

/// NR09B.7b.4: value identity of one semantic source presentation. The
/// snapshot equality covers the complete admitted style. Width, appearance
/// and host bindings are presentation inputs, not parse keys.
package struct SemanticMarkdownRequest: Equatable, Sendable {
    package let source: MarkdownSourceRequest
    package let style: SemanticStyleSnapshot
    package let adjustments: SemanticStyleContract.ReaderThemeAdjustments
    /// NR10.5 R2b: a document the host already prepared. The session uses
    /// it as is and never parses; `source` is its exact source request.
    /// Its display projection is made in the session, not in a view init.
    package let prepared: PreparedMarkdownDocument?

    package init(source: MarkdownSourceRequest, style: SemanticStyleSnapshot,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init()) {
        self.source = source
        self.style = style
        self.adjustments = adjustments
        self.prepared = nil
    }

    package init(document: PreparedMarkdownDocument, style: SemanticStyleSnapshot,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init()) {
        self.source = MarkdownSourceRequest(document.source, configuration: document.configuration,
            mathRecognition: document.mathRecognition)
        self.style = style
        self.adjustments = adjustments
        self.prepared = document
    }

    /// Prepared documents compare by their content-derived revision.
    package static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.source == rhs.source && lhs.style == rhs.style && lhs.adjustments == rhs.adjustments &&
            lhs.prepared?.revision == rhs.prepared?.revision
    }
}

/// NR10.5 R2b: the key of one semantic plan. With the content-derived
/// revision (R2a), equal keys mean equal plans in every view and document.
struct SemanticPlanKey: Equatable {
    let revision: UUID
    let style: SemanticStyleSnapshot
    let adjustments: SemanticStyleContract.ReaderThemeAdjustments
    let mode: SemanticStyleContract.ResolvedThemeColorMode
    let admission: SpecialContentAdmission
}

/// NR10.5 R2b: bounded, process-wide store of semantic plans shared by all
/// views, so many views of one document (or of identical blocks) build one
/// plan. Least recently used plans leave first; held values stay valid.
@MainActor
final class SemanticPlanStore {
    static let shared = SemanticPlanStore()
    static let maximumEntries = 64

    private var entries: [(key: SemanticPlanKey, value: SemanticCompoundCompositionPlan)] = []
    private(set) var builds = 0
    private(set) var hits = 0

    init() {}

    func plan(for key: SemanticPlanKey, build: () throws -> SemanticCompoundCompositionPlan)
        rethrows -> (plan: SemanticCompoundCompositionPlan, built: Bool) {
        if let index = entries.firstIndex(where: { $0.key == key }) {
            let entry = entries.remove(at: index)
            entries.append(entry)
            hits += 1
            return (entry.value, false)
        }
        let value = try build()
        builds += 1
        if entries.count >= Self.maximumEntries { entries.removeFirst() }
        entries.append((key, value))
        return (value, true)
    }

    var count: Int { entries.count }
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
    /// NR09C.1: revision-scoped host link grants; nil without an authority.
    let links: NativeSemanticLinks?
    /// NR09C.3: revision-scoped endnote navigation; nil without a navigator.
    var notes: NativeSemanticNotes? = nil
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
    /// NR09C.1: identity of the host link authority, if any.
    var linkAuthority: ObjectIdentifier? = nil
    /// NR09C.3: identity of the host document navigator, if any.
    var navigator: ObjectIdentifier? = nil
    /// NR09C.3b: language of prepared spoken labels (inline attachments).
    var language: SemanticAccessibilityStrings.Language = .english
    /// NR10.5 R1: which typed sources are special content; part of the
    /// plan identity.
    var admission: SpecialContentAdmission = .standard

    /// Inputs that make a previous result wrong rather than merely
    /// provisional (another width or binding set stays readable meanwhile).
    func sameDocument(as other: Self) -> Bool {
        request == other.request && mode == other.mode && admission == other.admission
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
    @ObservationIgnored private var links: (key: LinkKey, value: NativeSemanticLinks)?
    @ObservationIgnored private var notes: (key: LinkKey, value: NativeSemanticNotes)?

    @ObservationIgnored private var planBuilds = 0
    @ObservationIgnored private var nativePreparations = 0
    @ObservationIgnored private var analysisAttempts = 0
    @ObservationIgnored private var renderRequests = 0
    @ObservationIgnored private var staleDiscards = 0

    private typealias PlanKey = SemanticPlanKey
    private struct ImageKey: Equatable {
        let revision: UUID
        let catalog: UUID
        let language: SemanticAccessibilityStrings.Language
    }
    private struct AnalysisKey: Equatable { let revision: UUID; let provider: ObjectIdentifier }
    private struct RichKey: Equatable {
        let revision: UUID
        let appearance: RichArtifactAppearance
        let mathPointSize: Double
        let provider: ObjectIdentifier
    }
    private struct LinkKey: Equatable { let revision: UUID; let authority: ObjectIdentifier }
    private struct NativeKey: Equatable {
        let plan: PlanKey
        let width: Double
        let attachments: Set<PreparedNodeID>
        let links: Set<PreparedNodeID>
        let notes: Set<PreparedNodeID>
        let language: SemanticAccessibilityStrings.Language
    }

    @ObservationIgnored private let plans: SemanticPlanStore

    /// `plans` defaults to a private store; views share `SemanticPlanStore.shared`.
    init(cache: MarkdownPreparationCache = .init(), plans: SemanticPlanStore = .init()) {
        prepareSource = { request in try await cache.prepare(request) }
        self.plans = plans
    }

    // Test seam: deterministic delay/failure without a sleeping race.
    init(prepare: @escaping @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument) {
        prepareSource = prepare
        plans = .init()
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
        richProvider: (any NativeRichArtifactProvider)?,
        links linkAuthority: (any NativeLinkAuthority)? = nil,
        navigator: (any NativeDocumentNavigator)? = nil) async {
        guard !Task.isCancelled else { return }
        if current == inputs, case .ready = phase { return }
        let token = UUID()
        generation = token
        let sameDocument = current?.sameDocument(as: inputs) ?? false
        current = inputs
        if !sameDocument { phase = .loading }
        func stale() -> Bool {
            if generation != token { staleDiscards += 1; return true }
            return Task.isCancelled
        }

        // 1. Portable document (cache actor) and 2. semantic plan.
        let display: PreparedDisplayDocument
        let plan: SemanticCompoundCompositionPlan
        do {
            if let prepared = inputs.request.prepared {
                // NR10.5 R2b: host-prepared input; no parse, no cache. The
                // projection is made once per content revision.
                if let cached = self.display, cached.source == inputs.request.source,
                   cached.value.revision == prepared.revision {
                    display = cached.value
                } else {
                    let value = PreparedDisplayDocument(prepared)
                    self.display = (inputs.request.source, value)
                    display = value
                }
            } else if let cached = self.display, cached.source == inputs.request.source {
                display = cached.value
            } else {
                let value = try await prepareSource(inputs.request.source)
                if stale() { return }
                self.display = (inputs.request.source, value)
                display = value
            }
            let planKey = PlanKey(revision: display.revision, style: inputs.request.style,
                adjustments: inputs.request.adjustments, mode: inputs.mode, admission: inputs.admission)
            if let cached = self.plan, cached.key == planKey {
                plan = cached.value
            } else {
                let shared = try plans.plan(for: planKey) {
                    let selection = try SemanticStyleSelection(snapshot: inputs.request.style,
                        mode: inputs.mode, adjustments: inputs.request.adjustments)
                    guard let value = SemanticCompoundCompositionPlan.prepare(display, selection: selection,
                        admission: inputs.admission) else {
                        throw NativeSemanticSessionFailure.compositionRefused
                    }
                    return value
                }
                if shared.built { planBuilds += 1 }
                self.plan = (planKey, shared.plan)
                plan = shared.plan
            }
        } catch {
            guard generation == token else { staleDiscards += 1; return }
            phase = Task.isCancelled || error is CancellationError ? .idle : .failed(String(describing: error))
            return
        }

        // 3. Source-exact image catalog (synchronous, no decoding).
        var images: NativeSemanticImages?
        if let resources {
            let key = ImageKey(revision: display.revision, catalog: resources.identity,
                language: inputs.language)
            if let cached = self.images, cached.key == key {
                images = cached.value
            } else {
                let value = NativeSemanticImages.prepare(resources: resources, display: display, plan: plan,
                    strings: SemanticAccessibilityStrings(inputs.language))
                self.images = (key, value)
                images = value
            }
        }

        // NR09C.1: host link admission once per revision and authority.
        var links: NativeSemanticLinks?
        if let linkAuthority {
            let key = LinkKey(revision: display.revision, authority: ObjectIdentifier(linkAuthority))
            if let cached = self.links, cached.key == key {
                links = cached.value
            } else {
                let value = NativeSemanticLinks.prepare(authority: linkAuthority, plan: plan)
                self.links = (key, value)
                links = value
            }
        }

        // NR09C.3: endnote navigation once per revision and navigator.
        var notes: NativeSemanticNotes?
        if let navigator {
            let key = LinkKey(revision: display.revision, authority: ObjectIdentifier(navigator))
            if let cached = self.notes, cached.key == key {
                notes = cached.value
            } else {
                let value = NativeSemanticNotes.prepare(navigator: navigator, plan: plan)
                self.notes = (key, value)
                notes = value
            }
        }

        // Cached rich resolutions of this exact key remain bound at once.
        let richKey = richProvider.map { RichKey(revision: display.revision,
            appearance: inputs.mode == .dark ? .dark : .light, mathPointSize: inputs.mathPointSize,
            provider: ObjectIdentifier($0)) }
        if let richKey, rich?.key != richKey { rich = (richKey, [:]) }
        var resolutions: [PreparedNodeID: NativeRichResolution] = richKey == nil ? [:] : (rich?.value ?? [:])

        var codeHighlights: NativeSemanticCodeHighlights?
        func publish() -> Bool {
            let artwork = richKey == nil ? nil : NativeSemanticRichArtwork.prepare(resolutions, plan: plan,
                strings: SemanticAccessibilityStrings(inputs.language))
            var attachments = images?.inlineAttachments ?? [:]
            for (id, value) in artwork?.inlineAttachments ?? [:] { attachments[id] = value }
            let nativeKey = NativeKey(plan: PlanKey(revision: plan.revision, style: inputs.request.style,
                adjustments: inputs.request.adjustments, mode: inputs.mode, admission: inputs.admission),
                width: inputs.width, attachments: Set(attachments.keys),
                links: Set(links?.tokensByRun.keys.map { $0 } ?? []),
                notes: Set(notes?.tokensByRun.keys.map { $0 } ?? []),
                language: inputs.language)
            let preparation: NativeSemanticDocumentPreparation
            if let cached = native, cached.key == nativeKey {
                preparation = cached.value
            } else {
                let value: NativeSemanticDocumentPreparation
                do {
                    guard let prepared = try NativeSemanticSequenceRenderer.prepare(plan,
                            availableWidth: inputs.width, attachments: attachments, links: links,
                            notes: notes) else {
                        throw NativeSemanticSessionFailure.preparationRefused
                    }
                    value = prepared
                } catch let refusal as NativeSemanticProfileRefusal {
                    // NR09B.7c.1: the explicit profile refusal is published as is.
                    phase = .failed(refusal.description)
                    return false
                } catch {
                    phase = .failed(String(describing: NativeSemanticSessionFailure.preparationRefused))
                    return false
                }
                nativePreparations += 1
                native = (nativeKey, value)
                preparation = value
            }
            if let analysis, analysis.key.revision == display.revision,
               let highlighting, analysis.key.provider == ObjectIdentifier(highlighting.provider) {
                let theme = inputs.mode == .dark ? highlighting.dark : highlighting.light
                codeHighlights = NativeSemanticCodeHighlights.prepare(analysis.value, display: display,
                    preparation: preparation, theme: theme)
            } else {
                codeHighlights = nil
            }
            phase = .ready(.init(display: display, plan: plan, preparation: preparation,
                codeHighlights: codeHighlights, richArtwork: artwork, images: images, links: links,
                notes: notes))
            return true
        }
        guard publish() else { return }

        // 4. Highlight analysis once per revision and provider instance.
        if let highlighting {
            let key = AnalysisKey(revision: display.revision, provider: ObjectIdentifier(highlighting.provider))
            if analysis?.key != key {
                analysisAttempts += 1
                if let value = try? await highlighting.provider.prepare(display) {
                    if stale() { return }
                    analysis = (key, value)
                    guard publish() else { return }
                } else if stale() {
                    return
                }
            }
        }

        // 5. Sequential, bounded rich batch; readable sources stay visible.
        guard let richProvider, let richKey else { return }
        var retainedBytes = resolutions.values.reduce(0) { total, value in
            if case .ready(let art) = value { return total + art.pdf.count }
            return total
        }
        for occurrence in plan.richOccurrences.prefix(NativeSemanticRichArtwork.maximumOccurrences)
            where resolutions[occurrence.id] == nil {
            if stale() { return }
            guard let request = RichArtifactRequest(content: occurrence.source,
                    appearance: richKey.appearance, mathPointSize: richKey.mathPointSize) else {
                resolutions[occurrence.id] = .failed(occurrence.source,
                    "Rich artifact request exceeds the admitted profile.")
                continue
            }
            renderRequests += 1
            do {
                let art = try await richProvider.render(request)
                if stale() { return }
                guard art.request == request else { throw RichArtifactError.invalidArtwork }
                if request.content.kind.placement.contains(.inline), art.inlineMetrics == nil {
                    throw RichArtifactError.invalidInlineMetrics
                }
                guard retainedBytes + art.pdf.count <= NativeSemanticRichArtwork.maximumArtworkBytes else {
                    resolutions[occurrence.id] = .failed(occurrence.source, "Document artwork budget exceeded.")
                    rich = (richKey, resolutions)
                    continue
                }
                retainedBytes += art.pdf.count
                resolutions[occurrence.id] = .ready(art)
            } catch {
                if stale() || error is CancellationError { return }
                resolutions[occurrence.id] = .failed(occurrence.source,
                    String(String(describing: error).prefix(500)))
            }
            rich = (richKey, resolutions)
            guard publish() else { return }
        }
    }
}

enum NativeSemanticSessionFailure: Error, CustomStringConvertible {
    case compositionRefused, preparationRefused

    var description: String {
        switch self {
        case .compositionRefused: "The semantic composition refused this document and style."
        case .preparationRefused: "The native semantic preparation refused this width or binding set."
        }
    }
}
