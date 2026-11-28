// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

/// Explicit compound styles; the complete Document Style projection is later.
public struct NativeCompoundStyle: Equatable {
    public var quoteRail: Color
    public var quoteBackground: Color
    public var markerForeground: Color
    public var taskForeground: Color
    public var tableHeader: NativeInlineStyle
    public var tableBody: NativeInlineStyle
    public var tableBorder: Color
    public var tableHeaderBackground: Color
    public var tableBodyBackground: Color
    public var tableAlternateBackground: Color

    public init(
        quoteRail: Color = .secondary.opacity(0.6),
        quoteBackground: Color = .secondary.opacity(0.06),
        markerForeground: Color = .primary,
        taskForeground: Color = .secondary,
        tableHeader: NativeInlineStyle = .init(font: .system(size: 15, weight: .semibold),
                                              codeFont: .system(size: 14, design: .monospaced)),
        tableBody: NativeInlineStyle = .init(font: .system(size: 15),
                                            codeFont: .system(size: 14, design: .monospaced)),
        tableBorder: Color = .secondary.opacity(0.35),
        tableHeaderBackground: Color = .secondary.opacity(0.14),
        tableBodyBackground: Color = .secondary.opacity(0.025),
        tableAlternateBackground: Color = .secondary.opacity(0.075)
    ) {
        self.quoteRail = quoteRail
        self.quoteBackground = quoteBackground
        self.markerForeground = markerForeground
        self.taskForeground = taskForeground
        self.tableHeader = tableHeader
        self.tableBody = tableBody
        self.tableBorder = tableBorder
        self.tableHeaderBackground = tableHeaderBackground
        self.tableBodyBackground = tableBodyBackground
        self.tableAlternateBackground = tableAlternateBackground
    }
}

public struct NativeQuoteBlock {
    public let placements: [NativeBlockPlacement]
    public let rail: Color
    public let background: Color
}

public struct NativeListItem: Identifiable {
    public let id: PreparedNodeID
    public let marker: ListDisplayMarker
    public let checked: Bool?
    public let placements: [NativeBlockPlacement]
    public let gapBefore: Double
}

public struct NativeListBlock {
    public let tight: Bool
    public let items: [NativeListItem]
    public let markerFont: Font
    public let markerForeground: Color
    public let taskForeground: Color
}

public struct NativeTableCell: Identifiable {
    public let id: PreparedNodeID
    public let column: Int
    public let alignment: TableDisplayAlignment
    public let text: NativeInlineText
}

public struct NativeTableRow: Identifiable {
    public let id: PreparedNodeID
    public let isHeader: Bool
    public let background: Color
    public let cells: [NativeTableCell]
}

public struct NativeTableBlock {
    public let alignments: [TableDisplayAlignment]
    public let rows: [NativeTableRow]
    public let border: Color
}
