// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Shared horizontal tracks for one actual v2 table. Widths include
/// cell padding, not the two outer rules. No internal vertical rules.
/// Coordinates are relative to the table content including its outer rule.
public struct SemanticTableTrackLayout: Equatable, Sendable {
    public let viewportWidth: Double
    public let contentWidth: Double
    public let ruleWidth: Double
    public let columnWidths: [Double]
    public let columnOrigins: [Double]
    public let requiresHorizontalScroll: Bool

    /// Explicit new layout budget. A refusal must retain the table in a
    /// visible compatibility/fallback path; never truncate its columns.
    public static let maximumColumns = 256
    public static let maximumExtent: Double = 65_536

    /// NR09B.6c.1a RED. Intrinsic preferred and minimum tracks are supplied
    /// by the later native measurement stage. No font measurement here.
    public static func resolve(width: SemanticTableWidthRequest,
        availableWidth: Double, preferredColumnWidths: [Double],
        minimumColumnWidths: [Double], ruleWidth: Double) -> Self? {
        nil
    }
}
