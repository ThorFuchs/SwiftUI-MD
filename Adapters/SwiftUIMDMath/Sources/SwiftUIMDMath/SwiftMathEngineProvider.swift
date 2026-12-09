// SPDX-License-Identifier: Apache-2.0
import Foundation
import RhoeMathHeadless
import SwiftUIMD
import SwiftUIMDCore

public enum SwiftMathEngineProviderError: Error, Equatable, Sendable {
    /// Mermaid stays in the rich adapter; this provider owns only math.
    case unsupportedKind(RichArtifactKind)
    /// The engine refused the formula at the named stage.
    case engineRefused(stage: String, message: String)
    case notImplemented
}

public struct SwiftMathEngineStatistics: Sendable, Equatable {
    public let hits: Int
    public let producerCalls: Int
    public let retainedEntries: Int
    public let retainedPDFBytes: Int
}

/// NR07C: native math artwork and metrics from the exact Swift Math Engine
/// revision. Markdown math recognition stays in SwiftGFM. The engine receives
/// only the typed formula literal, mode, point size and appearance colour.
@MainActor
public final class SwiftMathEngineProvider: NativeRichArtifactProvider {
    public nonisolated static let revision =
        "swift-math-engine-2af331d4d36fa7c80f202a95d049267c105b20c6/math-opentype-pdf-1"

    public init() {}

    public func render(_ request: RichArtifactRequest) async throws -> NativeRichPDF {
        throw SwiftMathEngineProviderError.notImplemented
    }

    public func statistics() -> SwiftMathEngineStatistics {
        .init(hits: 0, producerCalls: 0, retainedEntries: 0, retainedPDFBytes: 0)
    }
}
