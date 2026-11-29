// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Reading width request, not a measured line length. CSS ch means
/// zero-glyph advance units, not a promise of a character count.
public enum SemanticReadingMeasure: Equatable, Sendable {
    case logicalPixels(Double)
    case zeroAdvanceUnits(Int)
}

public struct SemanticReadingGeometry: Equatable, Sendable {
    public let measure: SemanticReadingMeasure
    public let leading: Double
    public let paragraphSpacing: Double
}

public enum SemanticLeadingSource: Equatable, Sendable {
    case windowAdjustment
    case role(SemanticStyleContract.DocumentStyleRole)
    case headingBaseline(SemanticStyleContract.DocumentStyleRole)
}

/// Effective unitless line-height request, not additional native lineSpacing.
public struct SemanticLeadingValue: Equatable, Sendable {
    public let ratio: Double
    public let source: SemanticLeadingSource
}

/// Local before/after requests. Not collapsed margins or sibling placement.
public struct SemanticLocalBlockSpacing: Equatable, Sendable {
    public let before: Double
    public let after: Double
}

/// NR09B.5a RED boundaries: deliberate nil-returning scaffolds.
/// No native geometry, font measurement, or layout changes.
public enum SemanticGeometryProjection {
    public static func reading(selection: SemanticStyleSelection) -> SemanticReadingGeometry? {
        nil
    }

    public static func leading(selection: SemanticStyleSelection,
        rolePath: [SemanticStyleContract.DocumentStyleRole]) -> SemanticLeadingValue? {
        nil
    }

    public static func blockSpacing(selection: SemanticStyleSelection,
        role: SemanticStyleContract.DocumentStyleRole) -> SemanticLocalBlockSpacing? {
        nil
    }
}
