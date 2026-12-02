// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

public struct NativeCodeBlock {
    let highlightIdentity = UUID()
    let preparedCode: PreparedCode
    public let literal: String
    public let info: String
    public let richSource: RichArtifactSource?
    public let font: Font
    public let foreground: Color
    public let background: Color
}

public struct NativeMathBlock {
    public let formula: PreparedFormula
    public let source: RichArtifactSource
    public let fallback: NativeInlineText
}

public struct NativeDeferredBlock {
    public let preview: DeferredBlockPreview
    public let foreground: Color
    public let background: Color
}

/// Style-resolved block value. No views or parser state are retained.
public struct NativeMarkdownBlock: Identifiable {
    public enum Content {
        case paragraph(NativeInlineText)
        case heading(level: Int, text: NativeInlineText)
        case code(NativeCodeBlock)
        case mathDisplay(NativeMathBlock)
        case thematicBreak(Color)
        case quote(NativeQuoteBlock)
        case list(NativeListBlock)
        case table(NativeTableBlock)
        case deferred(NativeDeferredBlock)
    }

    public let id: PreparedNodeID
    public let content: Content
    public let spacing: BlockSpacing
}

public struct NativeBlockPlacement: Identifiable {
    public var id: PreparedNodeID { block.id }
    public let block: NativeMarkdownBlock
    public let gapBefore: Double
}

/// Immutable native presentation of a prepared document and explicit style.
public struct NativeMarkdownDocument {
    let highlightIdentity = UUID()
    let preparedDisplay: PreparedDisplayDocument
    public let revision: UUID
    public let source: String
    public let diagnostics: [RenderDiagnostic]
    public let placements: [NativeBlockPlacement]
    public var blocks: [NativeMarkdownBlock] { placements.map(\.block) }
}

@MainActor
public enum NativeMarkdownRenderer {
    /// Call outside SwiftUI body; reprepare on a new revision or style.
    public static func prepare(
        _ document: PreparedMarkdownDocument,
        style: NativeMarkdownStyle = .editorial
    ) -> NativeMarkdownDocument {
        prepare(PreparedDisplayDocument(document), style: style)
    }

    /// L3 preparation consumes the portable cached projection directly.
    /// No parse or portable reprojection when the explicit style changes.
    public static func prepare(
        _ display: PreparedDisplayDocument,
        style: NativeMarkdownStyle = .editorial
    ) -> NativeMarkdownDocument {
        let blocks = display.blocks.map { prepare($0, style: style) }
        return .init(preparedDisplay: display, revision: display.revision, source: display.document.source,
                     diagnostics: display.document.diagnostics,
                     placements: placements(blocks, policy: style.spacingPolicy))
    }

    /// Standalone preparation for container-level host composition.
    public static func prepare(
        _ projection: BlockDisplayProjection,
        style: NativeMarkdownStyle = .editorial
    ) -> NativeMarkdownBlock {
        let content: NativeMarkdownBlock.Content
        let spacing: BlockSpacing
        switch projection.content {
        case .paragraph(let inline):
            content = .paragraph(NativeInlineTextRenderer.prepare(inline, style: style.paragraph))
            spacing = style.spacings.paragraph
        case .heading(let level, let inline):
            content = .heading(level: level, text: NativeInlineTextRenderer.prepare(
                inline, style: style.headings.style(for: level)))
            spacing = style.spacings.heading
        case .code(let code):
            content = .code(.init(preparedCode: code, literal: code.literal, info: code.info,
                                  richSource: RichArtifactSource(code: code), font: style.codeFont,
                                  foreground: style.codeForeground, background: style.codeBackground))
            spacing = style.spacings.code
        case .mathDisplay(let formula):
            var fallback = AttributedString(formula.fallback)
            fallback.swiftUI.font = style.codeFont
            fallback.swiftUI.foregroundColor = style.fallbackForeground
            content = .mathDisplay(.init(formula: formula,
                source: .init(kind: .mathDisplay, source: formula.literal),
                fallback: .init(attributedString: fallback)))
            spacing = style.spacings.code
        case .thematicBreak:
            content = .thematicBreak(style.ruleForeground)
            spacing = style.spacings.rule
        case .quote(let children):
            let blocks = children.map { prepare($0, style: style) }
            content = .quote(.init(placements: placements(blocks, policy: style.spacingPolicy),
                                   rail: style.compounds.quoteRail,
                                   background: style.compounds.quoteBackground))
            spacing = style.spacings.quote
        case .list(let list):
            let items = list.items.enumerated().map { index, item in
                let blocks = item.blocks.map { prepare($0, style: style) }
                return NativeListItem(id: item.id, marker: item.marker, checked: item.checked,
                                      placements: placements(blocks, policy: style.spacingPolicy,
                                                             compact: list.tight),
                                      gapBefore: index == 0 ? 0 : (list.tight ? 4 : 12))
            }
            content = .list(.init(tight: list.tight, items: items, markerFont: style.paragraph.font,
                                  markerForeground: style.compounds.markerForeground,
                                  taskForeground: style.compounds.taskForeground))
            spacing = style.spacings.list
        case .table(let table):
            let appearance = style.compounds
            let rows = table.rows.enumerated().map { index, row in
                NativeTableRow(id: row.id, isHeader: row.isHeader,
                    background: row.isHeader ? appearance.tableHeaderBackground :
                        (index.isMultiple(of: 2) ? appearance.tableAlternateBackground : appearance.tableBodyBackground),
                    cells: row.cells.map { cell in
                        NativeTableCell(id: cell.id, column: cell.column, alignment: cell.alignment,
                            text: NativeInlineTextRenderer.prepare(cell.content,
                                style: row.isHeader ? appearance.tableHeader : appearance.tableBody))
                    })
            }
            content = .table(.init(alignments: table.alignments, rows: rows, border: appearance.tableBorder))
            spacing = style.spacings.table
        case .deferred(let preview):
            content = .deferred(.init(preview: preview, foreground: style.fallbackForeground,
                                      background: style.fallbackBackground))
            spacing = style.spacings.deferred
        }
        return .init(id: projection.id, content: content, spacing: spacing)
    }

    private static func placements(_ blocks: [NativeMarkdownBlock], policy: BlockSpacingPolicy,
                                   compact: Bool = false) -> [NativeBlockPlacement] {
        let gaps = policy.gapsBefore(blocks.map(\.spacing))
        return zip(blocks, gaps).map {
            .init(block: $0.0, gapBefore: compact ? min($0.1, 4) : $0.1)
        }
    }
}
