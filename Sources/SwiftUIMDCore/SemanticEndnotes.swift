// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Pinned-producer resolved reference number plus actual occurrence identity.
/// Backlinks target reference IDs, not inferred labels or source offsets.
public struct SemanticEndnoteReference: Equatable, Sendable {
    public let id: PreparedNodeID
    public let number: Int
    public let definitionID: PreparedNodeID
}

public struct SemanticEndnote: Sendable {
    public let id: PreparedNodeID
    public let number: Int
    public let label: String
    public let blocks: [BlockDisplayProjection]
    public let referenceIDs: [PreparedNodeID]
}

/// Read-only endnote projection. The original prepared document and source
/// remain intact. Rendering, routing and editor navigation are separate.
public struct SemanticEndnoteIndex: Sendable {
    public let revision: UUID
    public let bodyBlockIDs: [PreparedNodeID]
    public let notes: [SemanticEndnote]
    private let references: [PreparedNodeID: SemanticEndnoteReference]

    public func reference(for id: PreparedNodeID) -> SemanticEndnoteReference? { references[id] }
    public func note(number: Int) -> SemanticEndnote? {
        guard number > 0, number <= notes.count else { return nil }
        return notes[number - 1]
    }

    /// RED. Pinned cmark root suffix is ordered by resolved number.
    /// No label guessing, parsing of Markdown substrings or HTML round-trip.
    public static func prepare(_ display: PreparedDisplayDocument) -> Self? {
        nil
    }
}
