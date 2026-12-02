// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

/// A native Grid: backend row/cell order, common widths per column, explicit
/// alignment and row ink. Prefer intrinsic fit; otherwise scroll horizontally.
struct NativeTableView: View {
    let table: NativeTableBlock

    var body: some View {
        ViewThatFits(in: .horizontal) {
            grid
            ScrollView(.horizontal) {
                grid.fixedSize(horizontal: true, vertical: false)
            }
        }
        // Source order and left/right alignment are physical. SwiftUI
        // still shapes bidirectional text within each Text.
        .environment(\.layoutDirection, .leftToRight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var grid: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 1, verticalSpacing: 1) {
            ForEach(table.rows) { row in
                GridRow(alignment: .top) {
                    ForEach(row.cells) { cell in
                        NativeTableCellView(cell: cell, isHeader: row.isHeader)
                            .padding(8)
                            .frame(minWidth: 32, maxWidth: 220, maxHeight: .infinity,
                                   alignment: cell.alignment.frameAlignment)
                            .background(row.background)
                            .gridColumnAlignment(cell.alignment.horizontal)
                    }
                }
            }
        }
        .padding(1)
        .background(table.border)
    }
}

private struct NativeTableCellView: View {
    let cell: NativeTableCell
    let isHeader: Bool

    var body: some View {
        MarkdownInlineView(content: cell.text)
            .multilineTextAlignment(cell.alignment.textAlignment)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
    }
}

private extension TableDisplayAlignment {
    var horizontal: HorizontalAlignment {
        switch self {
        case .none, .left: .leading
        case .center: .center
        case .right: .trailing
        }
    }

    var textAlignment: TextAlignment {
        switch self {
        case .none, .left: .leading
        case .center: .center
        case .right: .trailing
        }
    }

    var frameAlignment: Alignment {
        switch self {
        case .none, .left: .topLeading
        case .center: .top
        case .right: .topTrailing
        }
    }
}
