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
    /// NR10.5 R2c: one top-level block of `prepared`; nil for the whole
    /// document. The plan keeps the whole document's context.
    package let block: PreparedNodeID?

    package init(source: MarkdownSourceRequest, style: SemanticStyleSnapshot,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init()) {
        self.source = source
        self.style = style
        self.adjustments = adjustments
        self.prepared = nil
        self.block = nil
    }

    package init(document: PreparedMarkdownDocument, block: PreparedNodeID? = nil,
        style: SemanticStyleSnapshot,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments = .init()) {
        self.source = MarkdownSourceRequest(document.source, configuration: document.configuration,
            mathRecognition: document.mathRecognition)
        self.style = style
        self.adjustments = adjustments
        self.prepared = document
        self.block = block
    }

    /// Prepared documents compare by their content-derived revision.
    package static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.source == rhs.source && lhs.style == rhs.style && lhs.adjustments == rhs.adjustments &&
            lhs.prepared?.revision == rhs.prepared?.revision && lhs.block == rhs.block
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
    /// NR10.5 R3: artwork engines for admitted special content; an explicit
    /// rich provider takes precedence.
    var engineCatalog: MarkdownEngineCatalog = .none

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
    /// Provider: the explicit provider's object identity, or the catalog
    /// annotation engine's identity (NR10.5 R4).
    private struct AnalysisKey: Equatable { let revision: UUID; let provider: AnyHashable }
    private struct RichKey: Equatable {
        let revision: UUID
        let appearance: RichArtifactAppearance
        let mathPointSize: Double
        /// Exactly one of provider and catalog.
        let provider: ObjectIdentifier?
        let catalog: MarkdownEngineCatalog?
        /// NR10.5 R3: catalog sizes derive from the resolved style.
        let plan: SemanticPlanKey?
    }
    private struct LinkKey: Equatable { let revision: UUID; let authority: ObjectIdentifier }
    private struct NativeKey: Equatable {
        let plan: PlanKey
        let width: Double
        /// NR10.5 R2c: the one top-level block of a block view.
        let block: PreparedNodeID?
        let attachments: Set<PreparedNodeID>
        let links: Set<PreparedNodeID>
        let notes: Set<PreparedNodeID>
        let language: SemanticAccessibilityStrings.Language
    }

    @ObservationIgnored private let plans: SemanticPlanStore
    /// NR10.5 R3: engine host; views share `MarkdownEngineHost.shared`.
    @ObservationIgnored private let engines: MarkdownEngineHost
    @ObservationIgnored private var leases: [String: MarkdownEngineLease] = [:]
    @ObservationIgnored private var annotationLease: MarkdownEngineLease?

    /// `plans` defaults to a private store; views share `SemanticPlanStore.shared`.
    init(cache: MarkdownPreparationCache = .init(), plans: SemanticPlanStore = .init(),
        engines: MarkdownEngineHost = .init()) {
        prepareSource = { request in try await cache.prepare(request) }
        self.plans = plans
        self.engines = engines
    }

    /// NR10.5 R3: this session no longer needs its engines; an engine no
    /// other session leases is released once its requests have finished.
    func releaseEngines() {
        leases = [:]
        annotationLease = nil
    }

    // Test seam: deterministic delay/failure without a sleeping race.
    init(prepare: @escaping @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument) {
        prepareSource = prepare
        plans = .init()
        engines = .init()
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

    /// The synchronous part of one presentation, up to its first
    /// publication. Highlight analysis and rich artwork continue from it.
    private struct Stage {
        let inputs: NativeSemanticPresentationInputs
        let token: UUID
        let display: PreparedDisplayDocument
        let plan: SemanticCompoundCompositionPlan
        let images: NativeSemanticImages?
        let links: NativeSemanticLinks?
        let notes: NativeSemanticNotes?
        let richKey: RichKey?
        let highlighting: NativeCodeHighlightOptions?

        /// NR10.5 R2c: a block view binds only occurrences inside its block.
        func contains(_ id: PreparedNodeID) -> Bool {
            guard let block = inputs.request.block else { return true }
            return id.path.starts(with: block.path)
        }
    }
    /// NR10.5 R2c: presented synchronously; `load` still owes the
    /// asynchronous steps of exactly this generation.
    @ObservationIgnored private var presented: Stage?

    private func begin(_ inputs: NativeSemanticPresentationInputs) -> UUID {
        let token = UUID()
        generation = token
        presented = nil
        let sameDocument = current?.sameDocument(as: inputs) ?? false
        current = inputs
        if !sameDocument { phase = .loading }
        return token
    }

    private func stale(_ token: UUID) -> Bool {
        if generation != token { staleDiscards += 1; return true }
        return Task.isCancelled
    }

    /// NR10.5 R2b: host-prepared input; no parse, no cache. The projection
    /// is made once per content revision.
    private func preparedDisplay(_ inputs: NativeSemanticPresentationInputs,
        _ prepared: PreparedMarkdownDocument) -> PreparedDisplayDocument {
        if let cached = self.display, cached.source == inputs.request.source,
           cached.value.revision == prepared.revision {
            return cached.value
        }
        let value = PreparedDisplayDocument(prepared)
        self.display = (inputs.request.source, value)
        return value
    }

    /// NR10.5 R2c: a host-prepared document is presented synchronously, in
    /// the update that learns the container width, without a placeholder.
    /// Source requests keep the asynchronous path through `load`.
    func present(_ inputs: NativeSemanticPresentationInputs, resources: NativeImageResources?,
        highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?,
        links linkAuthority: (any NativeLinkAuthority)? = nil,
        navigator: (any NativeDocumentNavigator)? = nil) {
        guard let prepared = inputs.request.prepared, inputs.width > 0 else { return }
        if current == inputs, case .ready = phase { return }
        let token = begin(inputs)
        presented = stage(inputs, token: token, display: preparedDisplay(inputs, prepared),
            resources: resources, highlighting: highlighting, richProvider: richProvider,
            links: linkAuthority, navigator: navigator)
    }

    func load(_ inputs: NativeSemanticPresentationInputs, resources: NativeImageResources?,
        highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?,
        links linkAuthority: (any NativeLinkAuthority)? = nil,
        navigator: (any NativeDocumentNavigator)? = nil) async {
        guard !Task.isCancelled else { return }
        let stage: Stage
        if let presented, presented.inputs == inputs, presented.token == generation {
            // NR10.5 R2c: already shown; continue with the asynchronous steps.
            self.presented = nil
            stage = presented
        } else {
            if current == inputs, case .ready = phase { return }
            let token = begin(inputs)
            // 1. Portable document (cache actor).
            let display: PreparedDisplayDocument
            if let prepared = inputs.request.prepared {
                display = preparedDisplay(inputs, prepared)
            } else if let cached = self.display, cached.source == inputs.request.source {
                display = cached.value
            } else {
                do {
                    let value = try await prepareSource(inputs.request.source)
                    if stale(token) { return }
                    self.display = (inputs.request.source, value)
                    display = value
                } catch {
                    guard generation == token else { staleDiscards += 1; return }
                    phase = Task.isCancelled || error is CancellationError
                        ? .idle : .failed(String(describing: error))
                    return
                }
            }
            guard let value = self.stage(inputs, token: token, display: display, resources: resources,
                highlighting: highlighting, richProvider: richProvider, links: linkAuthority,
                navigator: navigator) else { return }
            stage = value
        }
        await finish(stage, highlighting: highlighting, richProvider: richProvider)
    }

    /// 2. Semantic plan, 3. image catalog, links and notes, first publication.
    private func stage(_ inputs: NativeSemanticPresentationInputs, token: UUID,
        display: PreparedDisplayDocument, resources: NativeImageResources?,
        highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?,
        links linkAuthority: (any NativeLinkAuthority)?,
        navigator: (any NativeDocumentNavigator)?) -> Stage? {
        if let block = inputs.request.block,
           !display.document.blocks.contains(where: { $0.id == block }) {
            phase = .failed(NativeSemanticSessionFailure.blockOutsideDocument.description)
            return nil
        }
        let plan: SemanticCompoundCompositionPlan
        do {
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
            guard generation == token else { staleDiscards += 1; return nil }
            phase = Task.isCancelled || error is CancellationError ? .idle : .failed(String(describing: error))
            return nil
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
        let appearance: RichArtifactAppearance = inputs.mode == .dark ? .dark : .light
        let richKey: RichKey?
        if let richProvider {
            richKey = RichKey(revision: display.revision, appearance: appearance,
                mathPointSize: inputs.mathPointSize, provider: ObjectIdentifier(richProvider),
                catalog: nil, plan: nil)
        } else if !inputs.engineCatalog.isEmpty {
            richKey = RichKey(revision: display.revision, appearance: appearance,
                mathPointSize: inputs.mathPointSize, provider: nil, catalog: inputs.engineCatalog,
                plan: PlanKey(revision: display.revision, style: inputs.request.style,
                    adjustments: inputs.request.adjustments, mode: inputs.mode, admission: inputs.admission))
        } else {
            richKey = nil
        }
        if let richKey, rich?.key != richKey { rich = (richKey, [:]) }
        let stage = Stage(inputs: inputs, token: token, display: display, plan: plan, images: images,
            links: links, notes: notes, richKey: richKey, highlighting: highlighting)
        return publish(stage) ? stage : nil
    }

    private func publish(_ stage: Stage) -> Bool {
        let inputs = stage.inputs, plan = stage.plan, display = stage.display
        let resolutions = stage.richKey != nil && rich?.key == stage.richKey ? rich?.value ?? [:] : [:]
        let artwork = stage.richKey == nil ? nil : NativeSemanticRichArtwork.prepare(resolutions, plan: plan,
            strings: SemanticAccessibilityStrings(inputs.language), within: inputs.request.block)
        var attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
        for (id, value) in stage.images?.inlineAttachments ?? [:] where stage.contains(id) {
            attachments[id] = value
        }
        for (id, value) in artwork?.inlineAttachments ?? [:] where stage.contains(id) {
            attachments[id] = value
        }
        let nativeKey = NativeKey(plan: PlanKey(revision: plan.revision, style: inputs.request.style,
            adjustments: inputs.request.adjustments, mode: inputs.mode, admission: inputs.admission),
            width: inputs.width, block: inputs.request.block, attachments: Set(attachments.keys),
            links: Set(stage.links?.tokensByRun.keys.map { $0 } ?? []),
            notes: Set(stage.notes?.tokensByRun.keys.map { $0 } ?? []),
            language: inputs.language)
        let preparation: NativeSemanticDocumentPreparation
        if let cached = native, cached.key == nativeKey {
            preparation = cached.value
        } else {
            let value: NativeSemanticDocumentPreparation
            do {
                guard let prepared = try NativeSemanticSequenceRenderer.prepare(plan,
                        availableWidth: inputs.width, attachments: attachments, links: stage.links,
                        notes: stage.notes, block: inputs.request.block) else {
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
        var codeHighlights: NativeSemanticCodeHighlights?
        // An explicit provider wins; otherwise the catalog's annotation engine
        // with the default themes (NR10.5 R4).
        let highlighter: (identity: AnyHashable, light: NativeCodeTheme, dark: NativeCodeTheme)? =
            stage.highlighting.map { (AnyHashable(ObjectIdentifier($0.provider)), $0.light, $0.dark) }
            ?? inputs.engineCatalog.annotationEngine.map {
                (AnyHashable($0.identity), NativeCodeTheme.light, NativeCodeTheme.dark) }
        if let analysis, analysis.key.revision == display.revision, let highlighter,
           analysis.key.provider == highlighter.identity {
            let theme = inputs.mode == .dark ? highlighter.dark : highlighter.light
            codeHighlights = NativeSemanticCodeHighlights.prepare(analysis.value, display: display,
                preparation: preparation, theme: theme)
        }
        phase = .ready(.init(display: display, plan: plan, preparation: preparation,
            codeHighlights: codeHighlights, richArtwork: artwork, images: stage.images, links: stage.links,
            notes: stage.notes))
        return true
    }

    /// 4. Highlight analysis and 5. rich artwork; readable sources stay
    /// visible meanwhile.
    private func finish(_ stage: Stage, highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?) async {
        let token = stage.token, display = stage.display, plan = stage.plan
        // `present` and `load` carry the same providers for equal inputs.
        let stage = Stage(inputs: stage.inputs, token: token, display: display, plan: plan,
            images: stage.images, links: stage.links, notes: stage.notes, richKey: stage.richKey,
            highlighting: highlighting)

        // 4. Highlight analysis once per revision and provider instance.
        if let highlighting {
            let key = AnalysisKey(revision: display.revision,
                provider: AnyHashable(ObjectIdentifier(highlighting.provider)))
            if analysis?.key != key {
                analysisAttempts += 1
                if let value = try? await highlighting.provider.prepare(display) {
                    if stale(token) { return }
                    analysis = (key, value)
                    guard publish(stage) else { return }
                } else if stale(token) {
                    return
                }
            }
        } else if let annotation = stage.inputs.engineCatalog.annotationEngine,
                  !CodeHighlightInput.collect(display).isEmpty {
            // NR10.5 R4: the catalog's annotation engine starts only for a
            // document with code; its analysis is shared by every view.
            let key = AnalysisKey(revision: display.revision, provider: AnyHashable(annotation.identity))
            if analysis?.key != key {
                analysisAttempts += 1
                if annotationLease?.identity != annotation.identity {
                    annotationLease = engines.lease(annotation.identity)
                }
                if let value = try? await engines.analyze(display, with: annotation) {
                    if stale(token) { return }
                    analysis = (key, value)
                    guard publish(stage) else { return }
                } else if stale(token) {
                    return
                }
            }
        }

        // 5. Sequential, bounded rich batch; readable sources stay visible.
        guard let richKey = stage.richKey else { return }
        guard let richProvider else {
            if let catalog = richKey.catalog {
                await renderWithEngines(stage, catalog: catalog, richKey: richKey)
            }
            return
        }
        var resolutions = rich?.key == richKey ? rich?.value ?? [:] : [:]
        var retainedBytes = resolutions.values.reduce(0) { total, value in
            if case .ready(let art) = value { return total + art.pdf.count }
            return total
        }
        // NR10.5 R2c: a block view's budget covers its own occurrences only.
        let occurrences = plan.richOccurrences.filter { stage.contains($0.id) }
        for occurrence in occurrences.prefix(NativeSemanticRichArtwork.maximumOccurrences)
            where resolutions[occurrence.id] == nil {
            if stale(token) { return }
            guard let request = RichArtifactRequest(content: occurrence.source,
                    appearance: richKey.appearance, mathPointSize: richKey.mathPointSize) else {
                resolutions[occurrence.id] = .failed(occurrence.source,
                    "Rich artifact request exceeds the admitted profile.")
                continue
            }
            renderRequests += 1
            do {
                let art = try await richProvider.render(request)
                if stale(token) { return }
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
                if stale(token) || error is CancellationError { return }
                resolutions[occurrence.id] = .failed(occurrence.source,
                    String(String(describing: error).prefix(500)))
            }
            rich = (richKey, resolutions)
            guard publish(stage) else { return }
        }
    }

    /// NR10.5 R3: occurrences grouped by engine; engines run concurrently,
    /// each in document order under its own limit. Kinds without an engine
    /// keep their readable source.
    private func renderWithEngines(_ stage: Stage, catalog: MarkdownEngineCatalog,
        richKey: RichKey) async {
        let occurrences = stage.plan.richOccurrences.filter { stage.contains($0.id) }
            .prefix(NativeSemanticRichArtwork.maximumOccurrences)
        var groups: [(registration: MarkdownArtworkEngineRegistration, items: [SemanticRichOccurrence])] = []
        let done = rich?.key == richKey ? rich?.value ?? [:] : [:]
        for occurrence in occurrences where done[occurrence.id] == nil {
            guard let registration = catalog.artworkEngine(for: occurrence.source.kind) else { continue }
            if let index = groups.firstIndex(where: { $0.registration.identity == registration.identity }) {
                groups[index].items.append(occurrence)
            } else {
                groups.append((registration, [occurrence]))
            }
        }
        // Leases only for engines this document still needs.
        var needed: [String: MarkdownEngineLease] = [:]
        for group in groups {
            let identity = group.registration.identity
            needed[identity] = leases[identity] ?? engines.lease(identity)
        }
        leases = needed
        guard !groups.isEmpty else { return }
        engineStage = stage
        let token = stage.token
        // One main-actor task per engine; cancelling the load cancels them.
        let tasks = groups.map { group in
            let registration = group.registration, items = group.items
            return Task { @MainActor [weak self] in
                await self?.renderGroup(items, with: registration, token: token, richKey: richKey)
            }
        }
        await withTaskCancellationHandler {
            for task in tasks { await task.value }
        } onCancel: {
            for task in tasks { task.cancel() }
        }
    }

    @ObservationIgnored private var engineStage: Stage?

    private func renderGroup(_ items: [SemanticRichOccurrence],
        with registration: MarkdownArtworkEngineRegistration, token: UUID, richKey: RichKey) async {
        for occurrence in items {
            if stale(token) { return }
            guard let stage = engineStage, stage.token == token else { return }
            let pointSize = artworkPointSize(occurrence, stage: stage)
            guard let request = RichArtifactRequest(content: occurrence.source,
                    appearance: richKey.appearance, mathPointSize: pointSize) else {
                record(occurrence, .failed(occurrence.source, "Rich artifact request exceeds the admitted profile."),
                    stage: stage, richKey: richKey)
                continue
            }
            renderRequests += 1
            let resolution: NativeRichResolution
            do {
                let art = try await engines.render(request, with: registration)
                if stale(token) { return }
                guard art.request == request else { throw RichArtifactError.invalidArtwork }
                if request.content.kind.placement.contains(.inline), art.inlineMetrics == nil {
                    throw RichArtifactError.invalidInlineMetrics
                }
                let retained = (rich?.value ?? [:]).values.reduce(0) { total, value in
                    if case .ready(let art) = value { return total + art.pdf.count }
                    return total
                }
                resolution = retained + art.pdf.count <= NativeSemanticRichArtwork.maximumArtworkBytes
                    ? .ready(art) : .failed(occurrence.source, "Document artwork budget exceeded.")
            } catch {
                if stale(token) || error is CancellationError { return }
                resolution = .failed(occurrence.source, String(String(describing: error).prefix(500)))
            }
            guard record(occurrence, resolution, stage: stage, richKey: richKey) else { return }
        }
    }

    @discardableResult
    private func record(_ occurrence: SemanticRichOccurrence, _ resolution: NativeRichResolution,
        stage: Stage, richKey: RichKey) -> Bool {
        guard rich?.key == richKey else { return false }
        rich?.value[occurrence.id] = resolution
        return publish(stage)
    }

    /// The host's explicit size wins; otherwise the occurrence's resolved
    /// text size (style and reader adjustments), never a per-view choice.
    private func artworkPointSize(_ occurrence: SemanticRichOccurrence, stage: Stage) -> Double {
        if (1...128).contains(stage.inputs.mathPointSize) { return stage.inputs.mathPointSize }
        let selection = stage.plan.selection
        let size = stage.plan.context.rolePath(for: occurrence.id)
            .flatMap { SemanticTypographyProjection.resolve(selection: selection, rolePath: $0) }?
            .logicalFontPixels
            ?? SemanticTypographyProjection.resolve(selection: selection, rolePath: [.body, .paragraph])?
                .logicalFontPixels
            ?? 18
        return min(max(size, 1), 128)
    }
}

enum NativeSemanticSessionFailure: Error, CustomStringConvertible {
    case compositionRefused, preparationRefused, blockOutsideDocument

    var description: String {
        switch self {
        case .blockOutsideDocument: "The block is not a top-level block of this prepared document."
        case .compositionRefused: "The semantic composition refused this document and style."
        case .preparationRefused: "The native semantic preparation refused this width or binding set."
        }
    }
}
