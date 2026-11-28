// SPDX-License-Identifier: Apache-2.0
import SwiftGFM

/// A marker is structural display metadata, not a source token.
public enum ListDisplayMarker: Sendable, Equatable {
    case bullet
    case ordered(number: Int, delimiter: MarkdownListDelimiter)

    public var text: String {
        switch self {
        case .bullet: "•"
        case .ordered(let number, let delimiter):
            String(number) + (delimiter == .period ? "." : ")")
        }
    }
}

public struct ListDisplayItem: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let backendIndex: Int
    public let marker: ListDisplayMarker
    public let checked: Bool?
    public let blocks: [BlockDisplayProjection]
}

public struct ListDisplayProjection: Sendable {
    public let style: MarkdownListStyle
    public let tight: Bool
    public let items: [ListDisplayItem]

    init(_ list: PreparedList, configuration: MarkdownConfiguration) {
        style = list.style
        tight = list.tight
        items = list.items.enumerated().map { offset, item in
            let marker: ListDisplayMarker
            switch list.style {
            case .bullet: marker = .bullet
            case .ordered(let start, let delimiter):
                // Pinned cmark starts are bounded integers, and NR01 bounds
                // the admitted node count. Use ordinal, not backendIndex.
                marker = .ordered(number: start + offset, delimiter: delimiter)
            }
            return .init(id: item.id, sourceRange: item.sourceRange,
                         backendIndex: item.backendIndex, marker: marker,
                         checked: item.checked, blocks: item.blocks.map {
                             BlockDisplayProjection($0, configuration: configuration)
                         })
        }
    }
}

/// Physical column alignment. The native Grid keeps source column order.
public enum TableDisplayAlignment: Sendable, Equatable {
    case none, left, center, right

    init(_ value: MarkdownTableAlignment) {
        switch value {
        case .none: self = .none
        case .left: self = .left
        case .center: self = .center
        case .right: self = .right
        }
    }
}

public struct TableDisplayCell: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let column: Int
    public let alignment: TableDisplayAlignment
    public let content: InlineTextProjection
}

public struct TableDisplayRow: Sendable, Identifiable {
    public let id: PreparedNodeID
    public let sourceRange: MarkdownSourceRange?
    public let isHeader: Bool
    public let cells: [TableDisplayCell]
}

public struct TableDisplayProjection: Sendable {
    public let alignments: [TableDisplayAlignment]
    public let rows: [TableDisplayRow]

    init(_ table: PreparedTable, configuration: MarkdownConfiguration) {
        let columns = table.alignments.map(TableDisplayAlignment.init)
        alignments = columns
        // Preserve the actual backend geometry, including empty cells.
        // No independent Markdown splitting, padding or truncation.
        rows = table.rows.map { row in
            .init(id: row.id, sourceRange: row.sourceRange, isHeader: row.isHeader,
                  cells: row.cells.enumerated().map { index, cell in
                      .init(id: cell.id, sourceRange: cell.sourceRange, column: index,
                            alignment: columns.indices.contains(index) ? columns[index] : .none,
                            content: .init(cell.content, configuration: configuration))
                  })
        }
    }
}
