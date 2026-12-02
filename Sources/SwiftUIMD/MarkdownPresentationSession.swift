// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUIMDCore

/// Native style is a value, not an identity token. Equality covers all
/// current explicit style fields. Environment-only layout is not a parse key.
public struct NativeMarkdownRequest: Equatable {
    public let source: MarkdownSourceRequest
    public let style: NativeMarkdownStyle

    public init(source: MarkdownSourceRequest, style: NativeMarkdownStyle = .editorial) {
        self.source = source
        self.style = style
    }
}

public enum MarkdownPresentationPhase {
    case idle
    case loading
    case ready(NativeMarkdownDocument)
    case failed(String)
}

public struct MarkdownPresentationStatistics: Equatable {
    public let nativeBuilds: Int
    public let nativeHits: Int
    public let unchangedRequests: Int
    public let staleDiscards: Int
    public let cachedNativeVariants: Int
}

/// Main-actor publication and L3 native presentation cache. L1/L2 run on
/// the portable cache actor. An owner can share that actor among sessions;
/// the native cache is local and retains at most two styles of one revision.
@Observable @MainActor
public final class MarkdownPresentationSession {
    private struct NativeEntry {
        let style: NativeMarkdownStyle
        let document: NativeMarkdownDocument
    }

    public private(set) var phase: MarkdownPresentationPhase = .idle
    private var currentRequest: NativeMarkdownRequest?
    @ObservationIgnored private let prepareSource: @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var nativeEntries: [NativeEntry] = []
    @ObservationIgnored private var nativeRevision: UUID?
    @ObservationIgnored private var nativeBuilds = 0
    @ObservationIgnored private var nativeHits = 0
    @ObservationIgnored private var unchangedRequests = 0
    @ObservationIgnored private var staleDiscards = 0

    public init(cache: MarkdownPreparationCache = .init()) {
        prepareSource = { request in try await cache.prepare(request) }
    }

    // Test seam: deterministic delay/failure without a sleeping race.
    init(prepare: @escaping @Sendable (MarkdownSourceRequest) async throws -> PreparedDisplayDocument) {
        prepareSource = prepare
    }

    /// A changed view input is never allowed to show the old result, even
    /// before SwiftUI starts the new task or cancels the previous one.
    public func phase(for request: NativeMarkdownRequest) -> MarkdownPresentationPhase {
        currentRequest == request ? phase : .loading
    }

    public func load(_ request: NativeMarkdownRequest) async {
        guard !Task.isCancelled else { return }
        if currentRequest == request, case .ready = phase {
            unchangedRequests += 1
            return
        }
        let token = UUID()
        generation = token
        currentRequest = request
        phase = .loading

        do {
            let display = try await prepareSource(request.source)
            // Reject obsolete results before touching the native cache.
            guard generation == token else { staleDiscards += 1; return }
            try Task.checkCancellation()
            if nativeRevision != display.revision {
                nativeEntries.removeAll()
                nativeRevision = display.revision
            }
            let result: NativeMarkdownDocument
            if let index = nativeEntries.firstIndex(where: { $0.style == request.style }) {
                let entry = nativeEntries.remove(at: index)
                nativeEntries.append(entry)
                nativeHits += 1
                result = entry.document
            } else {
                result = NativeMarkdownRenderer.prepare(display, style: request.style)
                nativeBuilds += 1
                try Task.checkCancellation()
                if nativeEntries.count == 2 { nativeEntries.removeFirst() }
                nativeEntries.append(.init(style: request.style, document: result))
            }
            // No suspension since generation check; cancellation can still
            // happen from another thread while native preparation runs.
            try Task.checkCancellation()
            phase = .ready(result)
        } catch {
            guard generation == token else { staleDiscards += 1; return }
            if Task.isCancelled || error is CancellationError {
                phase = .idle
            } else {
                phase = .failed(String(describing: error))
            }
        }
    }

    public func statistics() -> MarkdownPresentationStatistics {
        .init(nativeBuilds: nativeBuilds, nativeHits: nativeHits,
              unchangedRequests: unchangedRequests, staleDiscards: staleDiscards,
              cachedNativeVariants: nativeEntries.count)
    }
}
