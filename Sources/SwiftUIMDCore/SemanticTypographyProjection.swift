// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Logical typography after contextual declaration resolution, before any
/// installed-font lookup or conversion to native geometry. Logical pixels
/// are not physical display pixels or a claim of native point parity.
public struct SemanticTypographyValue: Equatable, Sendable {
    public let font: SemanticStyleContract.ResolvedThemeFont
    public let logicalFontPixels: Double
    /// Absolute requested CSS-style weight (400/500/600/700/900 for the
    /// admitted vocabulary and relative bolder resolution).
    public let weight: Int
    public let slant: SemanticStyleContract.StyleFontSlant
}

/// NR09B.3a RED boundary. Deliberately does not produce a value yet.
/// Subsequent GREEN must resolve the actual admitted context, not add
/// native theme defaults or use the legacy InlineTraits as a cascade.
public enum SemanticTypographyProjection {
    public static func resolve(selection: SemanticStyleSelection,
        rolePath: [SemanticStyleContract.DocumentStyleRole]) -> SemanticTypographyValue? {
        nil
    }
}
