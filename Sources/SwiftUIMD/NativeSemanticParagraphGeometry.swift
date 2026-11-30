// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

public enum NativeSemanticParagraphIssue: Equatable, Sendable {
    case justificationDeferred
    case firstLineIndentDeferred
}

public struct NativeSemanticParagraphPreparation {
    public let vertical: NativeSemanticVerticalPreparation
    public let horizontal: SemanticParagraphHorizontalGeometry
    public let appliedAlignment: SemanticStyleContract.StyleAlignment
    public let appliedFirstLineIndentPoints: Double
    public let diagnostics: [NativeSemanticParagraphIssue]
}

@MainActor
public enum NativeSemanticParagraphRenderer {
    /// B.6b.3 RED. Reuse actual block preparation; no reparse.
    public static func prepare(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection,
        style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:]) throws -> NativeSemanticParagraphPreparation? {
        nil
    }
}

@MainActor
public struct NativeSemanticParagraphView: View {
    public let preparation: NativeSemanticParagraphPreparation
    public init(preparation: NativeSemanticParagraphPreparation) {
        self.preparation = preparation
    }
    // RED: deliberately does not apply alignment or first-line indent.
    public var body: some View {
        NativeSemanticVerticalBlockView(preparation: preparation.vertical)
    }
}
