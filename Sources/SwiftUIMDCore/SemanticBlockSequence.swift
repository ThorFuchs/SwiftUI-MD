// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A snapshot-local structural location, never a persistent editor anchor.
/// A list has item sequences; it is not flattened into its parent's sequence.
public enum SemanticBlockSequenceID: Hashable, Sendable {
    case document(UUID)
    case quote(PreparedNodeID)
    case listItem(PreparedNodeID)
    case footnote(PreparedNodeID)
}

public struct SemanticBlockSequence: Sendable {
    public let id: SemanticBlockSequenceID
    public let parent: SemanticBlockSequenceID?
    /// Quote/list/footnote block in the parent's sequence; nil for the root.
    public let containerBlockID: PreparedNodeID?
    public let blocks: [BlockDisplayProjection]
}

/// Read-only navigation of existing prepared blocks. No new parse, UI state,
/// edit authority, stable cross-revision anchors, or implicit expansion.
public struct SemanticBlockSequenceIndex: Sendable {
    public let revision: UUID
    public let root: SemanticBlockSequenceID
    private let sequences: [SemanticBlockSequenceID: SemanticBlockSequence]
    private let children: [PreparedNodeID: [SemanticBlockSequenceID]]
    private let containing: [PreparedNodeID: SemanticBlockSequenceID]

    public func sequence(_ id: SemanticBlockSequenceID) -> SemanticBlockSequence? { sequences[id] }
    public func childSequences(for blockID: PreparedNodeID) -> [SemanticBlockSequenceID] {
        children[blockID] ?? []
    }
    public func containingSequence(for blockID: PreparedNodeID) -> SemanticBlockSequenceID? {
        containing[blockID]
    }
    public func breadcrumbs(to id: SemanticBlockSequenceID) -> [SemanticBlockSequenceID]? {
        nil
    }

    /// RED: derive the hierarchy from genuine prepared occurrences.
    public static func prepare(_ display: PreparedDisplayDocument) -> Self? {
        nil
    }
}
