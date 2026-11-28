// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftGFM

/// Snapshot-local identity, not a persistent document anchor or an edit grant.
public struct PreparedNodeID: Sendable, Hashable {
    public let revision: UUID
    public let path: [Int]
}

/// A read-only render projection; the original source remains available.
public struct PreparedMarkdownDocument: Sendable {
    public let revision: UUID
    public let source: String
    public let configuration: MarkdownConfiguration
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
        case image(PreparedImage)
        case opaque(OpaqueContent)
        case footnoteReference(literal: String)
    }

    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let traits: InlineTraits
    public let link: LinkReference?
    public let content: Content
}
