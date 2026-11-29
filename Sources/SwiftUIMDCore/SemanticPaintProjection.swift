// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Effective inherited foreground, with explicit declaration provenance.
/// Logical sRGB only; no native paint, resource authority or color adaptation.
public struct SemanticForegroundValue: Equatable, Sendable {
    public let color: SemanticStyleContract.ResolvedThemeColor
    public let sourceRole: SemanticStyleContract.DocumentStyleRole
}

/// Local paint declaration, not an inherited text property. Table-row
/// striping and gradient geometry are later renderer responsibilities.
public enum SemanticSurfacePaint: Equatable, Sendable {
    case documentPaper(SemanticStyleContract.ResolvedThemeColor)
    case explicit(SemanticStyleContract.ResolvedThemeSurface)
    case paletteDefault(SemanticStyleContract.ResolvedThemeColor)
    case transparent
    case notApplicable
    case outsideProfile
    case reserved
}

/// NR09B.4a RED: these deliberately incomplete boundaries are not a
/// supported paint renderer. Resolve from the admitted snapshot only.
public enum SemanticPaintProjection {
    public static func foreground(selection: SemanticStyleSelection,
        rolePath: [SemanticStyleContract.DocumentStyleRole]) -> SemanticForegroundValue? {
        nil
    }

    public static func surface(selection: SemanticStyleSelection,
        role: SemanticStyleContract.DocumentStyleRole) -> SemanticSurfacePaint {
        .notApplicable
    }
}
