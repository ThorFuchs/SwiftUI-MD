// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

public enum NativeSemanticVerticalIssue: Equatable, Sendable {
    /// The requested ratio would require compression below native
    /// natural spacing. This slice never uses negative lineSpacing.
    case nativeMinimumRetained
    /// The homogeneous reference probe does not establish mixed-line metrics.
    case mixedLineMetricsDeferred
    case attachmentLineMetricsDeferred
    case legacyFallbackMetricsDeferred
}

/// A contextual unitless request and the native homogeneous-line estimate.
/// A nil natural/extra value is an explicit deferred measurement, not zero.
/// Actual individual rendered baseline locations are not stored here.
public struct NativeSemanticVerticalGeometry {
    public let leading: SemanticLeadingValue
    public let spacing: SemanticLocalBlockSpacing
    public let referenceFont: NativeSemanticFontResolution
    public let requestedBaselinePoints: Double
    public let naturalBaselinePoints: Double?
    public let additionalLineSpacingPoints: Double?
    public let diagnostics: [NativeSemanticVerticalIssue]
}

/// One actual paragraph or heading occurrence and its qualified paint.
/// No source editing or new resource authority.
public struct NativeSemanticVerticalPreparation {
    public let blockID: PreparedNodeID
    public let role: SemanticStyleContract.DocumentStyleRole
    public let headingLevel: Int?
    public let paint: NativeSemanticPaintPreparation
    public let geometry: NativeSemanticVerticalGeometry
}

/// NR09B.5b.2 RED. Do not infer a measured baseline from a CSS ratio.
/// The already qualified paint and font paths remain unchanged.
@MainActor
public enum NativeSemanticVerticalRenderer {
    public static func prepare(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection,
        style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
    ) throws -> NativeSemanticVerticalPreparation? {
        nil
    }
}

/// Opt-in paragraph/heading boundary. RED: no vertical geometry applied.
/// The host owns surrounding sibling/container placement and width.
@MainActor
public struct NativeSemanticVerticalBlockView: View {
    public let preparation: NativeSemanticVerticalPreparation

    public init(preparation: NativeSemanticVerticalPreparation) {
        self.preparation = preparation
    }

    public var body: some View {
        MarkdownInlineView(content: preparation.paint.text)
    }
}
