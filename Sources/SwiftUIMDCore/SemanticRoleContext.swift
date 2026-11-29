// SPDX-License-Identifier: Apache-2.0
import Foundation

// NR09B CONTEXT RED scaffolding. These deliberately unimplemented boundaries
// must not be admitted as production support. Existing rendering is unchanged.

extension PreparedInline {
    /// Semantic roles in source nesting order, outermost first. Inline leaf
    /// roles are appended when present; ordinary text and breaks add no role.
    public var semanticRolePath: [SemanticStyleContract.DocumentStyleRole] { [] }
}

extension InlineDisplayRun {
    /// The same ordered inline role path as the corresponding prepared leaf.
    public var semanticRolePath: [SemanticStyleContract.DocumentStyleRole] { [] }
}

/// Snapshot-local context index derived solely from a prepared display
/// document. The document body is the root; paper is not a text ancestor.
/// A foreign revision or unknown node has no context.
public struct SemanticRoleContextIndex: Sendable {
    public let revision: UUID

    public init(_ prepared: PreparedDisplayDocument) {
        revision = prepared.revision
    }

    public func rolePath(for id: PreparedNodeID) -> [SemanticStyleContract.DocumentStyleRole]? {
        nil
    }
}

/// Provenance of explicit inheritable text declarations, not computed
/// native typography. Nil means no explicit owner in the admitted context.
/// Relative weights, decoration painting, defaults and geometry remain
/// separate from this boundary.
public struct SemanticTextContextDeclarations: Sendable {
    public init(selection: SemanticStyleSelection,
                rolePath: [SemanticStyleContract.DocumentStyleRole]) {}

    public func sourceRole(for property: SemanticStyleContract.DocumentStyleProperty)
        -> SemanticStyleContract.DocumentStyleRole? {
        nil
    }
}
