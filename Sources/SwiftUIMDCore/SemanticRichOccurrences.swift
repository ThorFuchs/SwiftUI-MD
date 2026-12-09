// SPDX-License-Identifier: Apache-2.0
import Foundation

/// NR09B.7b.2: one actual rich-artifact occurrence of a semantic plan.
/// Typed inline formulas, display formulas and explicitly named fences only;
/// no dollar scanning, synthetic fences or second grammar.
public struct SemanticRichOccurrence: Sendable, Hashable {
    public enum Placement: Sendable, Hashable { case inline, block }

    public let id: PreparedNodeID
    public let source: RichArtifactSource
    public let placement: Placement
    /// Readable fallback and accessibility label: the delimited formula
    /// fallback, or the exact fence literal.
    public let fallback: String
}

extension SemanticCompoundCompositionPlan {
    /// Document order over the admitted plan: root first, each container's
    /// retained child sequence in place, endnote bodies at the root suffix.
    /// The caller applies its own request budget.
    public var richOccurrences: [SemanticRichOccurrence] {
        // NR09B.7b.2 RED scaffold: no occurrence is collected yet.
        []
    }
}
