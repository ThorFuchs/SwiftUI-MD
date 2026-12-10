// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftGFM

/// Snapshot-local identity, not a persistent document anchor or an edit grant.
public struct PreparedNodeID: Sendable, Hashable {
    public let revision: UUID
    public let path: [Int]
}

/// Explicit parser profile, separate from ordinary GFM configuration.
public enum MarkdownMathRecognition: Sendable, Equatable {
    case disabled, enabled
    /// Explicitly allow inline math in the producer's decoded GFM cell content.
    case enabledIncludingTableCells
}

/// Captured by SwiftGFM before Markdown inline interpretation. The literal
/// and fallback retain producer spelling; origin identifies its authority.
/// Decoded cell spelling is not an exact document byte range.
/// The index is document-local.
/// PreparedNodeID remains the separate revision-scoped occurrence identity.
public struct PreparedFormula: Sendable {
    public let index: Int
    public let literal: String
    public let fallback: String
    public let origin: MarkdownMathOrigin

    init(_ occurrence: MarkdownMathOccurrence) {
        index = occurrence.index
        literal = occurrence.literal
        fallback = occurrence.source
        origin = occurrence.origin
    }
}

/// A read-only render projection; the original source remains available.
public struct PreparedMarkdownDocument: Sendable {
    /// NR10.5 R2a: derived from the exact source bytes, configuration, math
    /// profile and preparer profile. Identical input gives the identical
    /// revision within one process; different input a different one.
    public let revision: UUID
    public let source: String
    public let configuration: MarkdownConfiguration
    public let mathRecognition: MarkdownMathRecognition
    public let containsTablesWithoutMath: Bool
    public let blocks: [PreparedBlock]
    public let diagnostics: [RenderDiagnostic]
}

public struct RenderDiagnostic: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        case rawHTML
        case customNode
        case deferredFootnote
    }

    public let kind: Kind
    public let nodeID: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
}

public struct PreparedBlock: Sendable, Identifiable {
    public enum Content: Sendable {
        case paragraph([PreparedInline])
        case heading(level: Int, content: [PreparedInline])
        case quote([PreparedBlock])
        case list(PreparedList)
        case table(PreparedTable)
        case code(PreparedCode)
        case mathDisplay(PreparedFormula)
        case thematicBreak
        case opaque(OpaqueContent)
        case footnoteDefinition(literal: String, blocks: [PreparedBlock])
    }

    public let id: PreparedNodeID
    /// Raw inclusive backend coordinates, not a byte range.
    public let sourceRange: MarkdownSourceRange?
    public let content: Content
}

public struct PreparedList: Sendable {
    public let style: MarkdownListStyle
    public let tight: Bool
    public let items: [PreparedListItem]
}

public struct PreparedListItem: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let backendIndex: Int
    /// nil for an ordinary item; false/true for an unchecked/checked task.
    public let checked: Bool?
    public let blocks: [PreparedBlock]
}

public struct PreparedTable: Sendable {
    public let alignments: [MarkdownTableAlignment]
    public let rows: [PreparedTableRow]
}

public struct PreparedTableRow: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let isHeader: Bool
    public let cells: [PreparedTableCell]
}

public struct PreparedTableCell: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let content: [PreparedInline]
}

public struct PreparedCode: Sendable {
    public let literal: String
    public let info: String
    public let fence: MarkdownCodeFence?
}

/// Inert backend values, not necessarily exact excerpts of the original source.
public enum OpaqueContent: Sendable, Equatable {
    case html(String)
    case custom(onEnter: String, onExit: String, hasChildren: Bool)
}

public struct InlineTraits: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static let emphasis = Self(rawValue: 1 << 0)
    public static let strong = Self(rawValue: 1 << 1)
    public static let strikethrough = Self(rawValue: 1 << 2)
}

/// Parsed destination metadata only. It grants no network or file access.
public struct LinkReference: Sendable, Equatable {
    public let destination: String
    public let title: String
}

public struct PreparedImage: Sendable {
    public let destination: String
    public let title: String
    public let alt: [PreparedInline]
}

public struct PreparedInline: Sendable, Identifiable {
    public enum Content: Sendable {
        case text(String)
        case softBreak
        case hardBreak
        case code(String)
        case mathInline(PreparedFormula)
        case image(PreparedImage)
        case opaque(OpaqueContent)
        case footnoteReference(literal: String)
    }

    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let traits: InlineTraits
    /// Actual outer-to-inner typed inline ancestry, including a semantic
    /// leaf role where applicable. Traits remain a compatibility summary.
    public let semanticRolePath: [SemanticStyleContract.DocumentStyleRole]
    public let link: LinkReference?
    public let content: Content
}
