// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum SemanticTableWidthRequest: Equatable, Sendable {
    case legacyIntrinsic
    case fillAvailable
    case maximumLogicalPixels(Double)
}

/// Source alignment and occurrence IDs are preserved. Text values
/// refer to the cell context, not to each inline leaf or fallback glyph.
public struct SemanticTableCellGeometry: Equatable, Sendable {
    public let id: PreparedNodeID
    public let column: Int
    public let alignment: TableDisplayAlignment
    public let runIDs: [PreparedNodeID]
    public let typography: SemanticTypographyValue
    public let foreground: SemanticForegroundValue
    public let surface: SemanticSurfacePaint
}

public struct SemanticTableRowGeometry: Equatable, Sendable {
    public let id: PreparedNodeID
    public let isHeader: Bool
    /// One-based body ordinal, independent of header count.
    public let bodyOrdinal: Int?
    public let declaredSurface: SemanticSurfacePaint
    /// Row-local effective paint (even body rows are transparent in v2).
    public let surface: SemanticSurfacePaint
    public let cells: [SemanticTableCellGeometry]
}

/// Local compound layers. Do not turn a row gradient into a separate
/// gradient for each cell. This is not a measured column/row layout.
public struct SemanticTableGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let columns: [TableDisplayAlignment]
    public let width: SemanticTableWidthRequest
    public let spacing: SemanticLocalBlockSpacing?
    public let surface: SemanticSurfacePaint
    public let ruleColor: SemanticStyleContract.ResolvedThemeColor
    public let ruleWidth: Double
    public let cellPaddingBlock: Double
    public let cellPaddingInline: Double
    public let rows: [SemanticTableRowGeometry]
}

public enum SemanticTableProjection {
    /// B.6b.1 RED: actual indexed table only; no placement or CSS execution.
    public static func prepare(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection) -> SemanticTableGeometry? {
        nil
    }
}
