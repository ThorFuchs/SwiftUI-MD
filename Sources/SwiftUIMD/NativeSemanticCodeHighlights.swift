// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// NR09B.7b.1: host-supplied code highlights bound to the actual semantic
/// code and raw HTML block occurrences of one immutable preparation.
/// The semantic style stays the authority for the code font, default ink
/// and surface; the code theme contributes scope colors and bold/italic
/// only. Exact source bytes must survive, otherwise the literal is shown.
/// No analysis, execution or HTML interpretation happens here.
public struct NativeSemanticCodeHighlights: Sendable {
    public static let maximumBytes = 128 * 1024
    public static let maximumRuns = 16384

    public let revision: UUID
    private let values: [PreparedNodeID: (literal: String, text: AttributedString)]

    public var count: Int { values.count }
    public var blockIDs: Set<PreparedNodeID> { Set(values.keys) }

    /// Prepare outside view body for a whole-document preparation.
    @MainActor public static func prepare(_ highlights: PreparedCodeHighlights,
        display: PreparedDisplayDocument, preparation: NativeSemanticDocumentPreparation,
        theme: NativeCodeTheme) -> Self {
        prepare(highlights, display: display, revision: preparation.revision,
            candidates: preparation.codeCandidates, theme: theme)
    }

    /// Prepare outside view body for an expanded focus preparation.
    @MainActor public static func prepare(_ highlights: PreparedCodeHighlights,
        display: PreparedDisplayDocument, preparation: NativeSemanticFocusedPreparation,
        theme: NativeCodeTheme) -> Self {
        prepare(highlights, display: display, revision: preparation.revision,
            candidates: preparation.codeCandidates, theme: theme)
    }

    @MainActor private static func prepare(_ highlights: PreparedCodeHighlights,
        display: PreparedDisplayDocument, revision: UUID,
        candidates: [PreparedNodeID: NativeSemanticCodeBlockPreparation],
        theme: NativeCodeTheme) -> Self {
        // NR09B.7b.1 RED scaffold: no occurrence is admitted yet.
        .init(revision: revision, values: [:])
    }

    fileprivate init(revision: UUID,
        values: [PreparedNodeID: (literal: String, text: AttributedString)]) {
        self.revision = revision
        self.values = values
    }

    /// Exact occurrence and literal; anything else keeps the literal path.
    func highlighted(_ preparation: NativeSemanticCodeBlockPreparation) -> AttributedString? {
        guard preparation.blockID.revision == revision,
              let value = values[preparation.blockID],
              value.literal.utf8.elementsEqual(preparation.literal.utf8) else { return nil }
        return value.text
    }
}

private struct NativeSemanticCodeHighlightsKey: EnvironmentKey {
    static let defaultValue: NativeSemanticCodeHighlights? = nil
}

extension EnvironmentValues {
    var nativeSemanticCodeHighlights: NativeSemanticCodeHighlights? {
        get { self[NativeSemanticCodeHighlightsKey.self] }
        set { self[NativeSemanticCodeHighlightsKey.self] = newValue }
    }
}
