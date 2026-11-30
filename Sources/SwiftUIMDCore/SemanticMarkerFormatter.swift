// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Presentation metadata only. No generated Markdown/source occurrence.
public enum SemanticMarkerLabel: Equatable, Sendable {
    case bullet(SemanticStyleContract.StyleMarkerKind)
    case counter(String, usedDecimalFallback: Bool)
}

public enum SemanticMarkerFormatter {
    /// B.6b.2 RED. Preserve the structural ordinal and delimiter.
    /// Do not infer counters from source text or from visible task markers.
    public static func label(_ marker: ListDisplayMarker,
        kind: SemanticStyleContract.StyleMarkerKind) -> SemanticMarkerLabel? {
        nil
    }
}
