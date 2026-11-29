// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Decoration coverage, not inherited text-decoration-line. Explicit
/// none introduces no line but cannot erase an ancestor's painted line.
/// Strike is structural Markdown, including v1. Repeated roles retained.
public struct SemanticInlineDecoration: Equatable, Sendable {
    public let underlineSources: [SemanticStyleContract.DocumentStyleRole]
    public let strike: Bool
}

/// Local two-stop gradient axis in native logical coordinates, with the
/// center at (width/2, height/2), x right, y down, 0 degrees right.
/// Endpoints can extend outside the rect. No pixel or native rendering.
public struct SemanticGradientAxis: Equatable, Sendable {
    public let startX: Double
    public let startY: Double
    public let endX: Double
    public let endY: Double

    /// NR09B.4b RED scaffold, not a supported projection.
    public static func resolve(width: Double, height: Double, degrees: Double) -> Self? {
        nil
    }
}

public enum SemanticDecorationProjection {
    /// NR09B.4b RED scaffold. No implicit UA default link decoration.
    public static func resolve(selection: SemanticStyleSelection,
        rolePath: [SemanticStyleContract.DocumentStyleRole]) -> SemanticInlineDecoration? {
        nil
    }
}
