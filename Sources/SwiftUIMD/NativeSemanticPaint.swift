// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

public enum NativeSemanticPaintIssue: Equatable, Sendable {
    case legacyFallbackPaint
    case inlineGradientUnsupported
    case inlineBoxGeometryDeferred
    /// Run-local native line painting approximates ancestor decoration
    /// coverage; no promise of exact CSS line color or continuity.
    case decorationFlattened
}

public struct NativeSemanticInlinePaintReceipt {
    /// Nil for a deliberately retained legacy fallback, not an unknown color.
    public let foreground: SemanticForegroundValue?
    public let surface: SemanticSurfacePaint
    public let decoration: SemanticInlineDecoration?
    public let diagnostics: [NativeSemanticPaintIssue]
}

public struct NativeSemanticPaintPreparation {
    public let text: NativeInlineText
    public let fonts: [PreparedNodeID: NativeSemanticFontResolution]
    public let paints: [PreparedNodeID: NativeSemanticInlinePaintReceipt]
    public let selection: SemanticStyleSelection
    public let revision: UUID
}

/// Opt-in paint on the qualified native typography/attachment path.
/// RED scaffold only; no implicit link or resource authority.
@MainActor
public enum NativeSemanticPaintRenderer {
    public static func prepare(_ projection: InlineTextProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection,
        style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
    ) throws -> NativeSemanticPaintPreparation? {
        nil
    }
}

/// Geometry-owned local surface, not a text background or full container
/// integration. No host theme lookup in body. RED scaffold.
public struct NativeSemanticSurfaceView: View {
    public let paint: SemanticSurfacePaint

    public var body: some View { Color.clear }
}

@MainActor
public enum NativeSemanticSurfaceRenderer {
    public static func prepare(_ paint: SemanticSurfacePaint) -> NativeSemanticSurfaceView? {
        nil
    }
}
