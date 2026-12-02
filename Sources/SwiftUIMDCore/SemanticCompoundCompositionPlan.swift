// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A direct block entry, not a second parsed tree or an editor anchor.
/// Leaves retain the exact prepared projection for subsequent native
/// preparation; compound geometry is resolved from the original role path.
public struct SemanticCompoundBlockPlan: Identifiable, Sendable {
    public enum Content: Sendable {
        case leaf
        case quote(SemanticQuoteGeometry, sequence: SemanticBlockSequenceID)
        case list(SemanticListGeometry, itemSequences: [SemanticBlockSequenceID])
    }

    public let block: BlockDisplayProjection
    public var id: PreparedNodeID { block.id }
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let content: Content
}

/// One immediate sequence; nested blocks stay atomic at this level.
/// Local before/after spacing belongs to the individual block renderer.
/// No second inter-block gap or implicit margin collapse is introduced here.
public struct SemanticCompoundSequencePlan: Sendable {
    public let id: SemanticBlockSequenceID
    public let parent: SemanticBlockSequenceID?
    public let containerBlockID: PreparedNodeID?
    public let breadcrumbs: [SemanticBlockSequenceID]
    public let blocks: [SemanticCompoundBlockPlan]
}

/// A snapshot-local, read-only composition plan shared by the root and
/// focused sequence readers. Native layout/attachment preparation is a
/// separate phase. Endnote body composition is not admitted in this slice.
public struct SemanticCompoundCompositionPlan: Sendable {
    public let revision: UUID
    public let root: SemanticBlockSequenceID
    public let selection: SemanticStyleSelection
    public let context: SemanticRoleContextIndex
    private let sequences: [SemanticBlockSequenceID: SemanticCompoundSequencePlan]

    public func sequence(_ id: SemanticBlockSequenceID) -> SemanticCompoundSequencePlan? {
        sequences[id]
    }

    public static func prepare(_ display: PreparedDisplayDocument,
        selection: SemanticStyleSelection) -> Self? {
        // Deliberate RED scaffold: no partial or fabricated plan.
        // Implement only after the new named witnesses fail as expected.
        nil
    }
}
