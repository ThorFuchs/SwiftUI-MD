// SPDX-License-Identifier: Apache-2.0
import Foundation

/// NR09C.3: one displayed reference to an endnote: the actual reference run
/// and the block that contains it (the scroll anchor of a backlink).
public struct SemanticEndnoteReferenceSite: Sendable, Hashable {
    public let runID: PreparedNodeID
    public let blockID: PreparedNodeID
    /// 1-based position among the references to the same note.
    public let ordinal: Int
}

/// NR09C.3: navigation facts of one validated endnote. Derived from the
/// pinned producer's endnote index only; never from labels or source text.
public struct SemanticEndnoteTarget: Sendable, Hashable {
    public let number: Int
    /// The endnote block in the root suffix (the scroll anchor of a jump).
    public let definitionBlockID: PreparedNodeID
    public let references: [SemanticEndnoteReferenceSite]
}

extension SemanticCompoundCompositionPlan {
    /// Endnotes in number order with their displayed reference sites.
    /// Empty without a validated endnote index.
    public var endnoteTargets: [SemanticEndnoteTarget] { [] }
}
