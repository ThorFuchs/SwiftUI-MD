// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Disclosed limits of the NR09B.6c.3 semantic leaves. Each is a
/// visible preparation receipt, never a silent capability claim.
public enum NativeSemanticLeafIssue: Equatable, Sendable {
    /// Highlight presentation joins the semantic lifecycle in NR09B.7;
    /// the exact literal is shown in the admitted code typography.
    case codeHighlightBindingDeferred
    /// Math/diagram artwork binding joins with the native math provider;
    /// the exact source is shown instead of artwork.
    case richArtworkBindingDeferred
    /// The canonical pre inset is not part of the admitted vocabulary.
    case codeInsetNotProjected
    /// Display math is a rich-content role outside the V2 profile; local
    /// spacing reuses the admitted paragraph spacing.
    case displayMathSpacingFromParagraph
}

/// One actual fenced or indented code block in the code role context.
/// Source bytes are conserved; no analysis or execution.
public struct NativeSemanticCodeBlockPreparation {
    public let blockID: PreparedNodeID
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let literal: String
    public let info: String
    public let font: NativeSemanticFontResolution
    public let foreground: SemanticForegroundValue
    public let surface: SemanticSurfacePaint
    public let spacing: SemanticLocalBlockSpacing
    public let diagnostics: [NativeSemanticLeafIssue]
}

/// One actual thematic break; rule ink and local spacing only.
public struct NativeSemanticRulePreparation {
    public let blockID: PreparedNodeID
    public let foreground: SemanticForegroundValue
    public let spacing: SemanticLocalBlockSpacing
}

/// One actual typed display formula, shown as its exact delimited source.
public struct NativeSemanticDisplayMathPreparation {
    public let blockID: PreparedNodeID
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let source: String
    public let font: NativeSemanticFontResolution
    public let foreground: SemanticForegroundValue
    public let spacing: SemanticLocalBlockSpacing
    public let diagnostics: [NativeSemanticLeafIssue]
}

/// Semantic leaf preparation outside view body. Uses the actual indexed
/// role path; no parse, provider, resource access or hand-written style.
@MainActor
public enum NativeSemanticLeafRenderer {
    private typealias Role = SemanticStyleContract.DocumentStyleRole

    private static func font(selection: SemanticStyleSelection,
        rolePath: [Role]) -> NativeSemanticFontResolution? {
        let installed = NativeSemanticFontResolver.installedFamilies()
        guard let value = SemanticTypographyProjection.resolve(selection: selection, rolePath: rolePath),
              let plan = SemanticNativeFontPlan.resolve(value, availableFamilies: installed) else { return nil }
        return NativeSemanticFontResolver.resolve(plan, installed: installed)
    }

    private static func validSpacing(_ spacing: SemanticLocalBlockSpacing) -> Bool {
        spacing.before.isFinite && spacing.before >= 0 && spacing.after.isFinite && spacing.after >= 0
    }

    public static func prepareCode(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection
    ) -> NativeSemanticCodeBlockPreparation? {
        guard case .code(let code) = block.content,
              block.id.revision == context.revision,
              let path = context.rolePath(for: block.id),
              let codeIndex = path.lastIndex(of: .code),
              path.index(after: codeIndex) >= path.count - 1,
              let font = font(selection: selection, rolePath: path),
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: path),
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .code),
              validSpacing(spacing) else { return nil }
        let surface = SemanticPaintProjection.surface(selection: selection, role: .code)
        switch surface {
        case .outsideProfile, .reserved, .notApplicable: return nil
        default: break
        }
        var diagnostics: [NativeSemanticLeafIssue] = [.codeInsetNotProjected]
        if path.last == .displayMath || path.last == .diagram {
            diagnostics.append(.richArtworkBindingDeferred)
        } else if CodeHighlightLanguage.explicit(for: code) != nil {
            diagnostics.append(.codeHighlightBindingDeferred)
        }
        return .init(blockID: block.id, rolePath: path, literal: code.literal, info: code.info,
            font: font, foreground: foreground, surface: surface, spacing: spacing,
            diagnostics: diagnostics)
    }

    public static func prepareRule(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection
    ) -> NativeSemanticRulePreparation? {
        guard case .thematicBreak = block.content,
              block.id.revision == context.revision,
              let path = context.rolePath(for: block.id), path.last == .thematicBreak,
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: path),
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .thematicBreak),
              validSpacing(spacing) else { return nil }
        return .init(blockID: block.id, foreground: foreground, spacing: spacing)
    }

    public static func prepareDisplayMath(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection
    ) -> NativeSemanticDisplayMathPreparation? {
        guard case .mathDisplay(let formula) = block.content,
              block.id.revision == context.revision,
              let path = context.rolePath(for: block.id), path.last == .displayMath,
              let font = font(selection: selection, rolePath: path),
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: path),
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .paragraph),
              validSpacing(spacing) else { return nil }
        return .init(blockID: block.id, rolePath: path, source: formula.fallback, font: font,
            foreground: foreground, spacing: spacing,
            diagnostics: [.richArtworkBindingDeferred, .displayMathSpacingFromParagraph])
    }
}

/// Code literal on its geometry-owned surface. No analysis in body.
@MainActor
struct NativeSemanticCodeBlockView: View {
    let preparation: NativeSemanticCodeBlockPreparation

    var body: some View {
        let ink = nativePaintColor(preparation.foreground.color)
        VStack(alignment: .leading, spacing: 8) {
            if !preparation.info.isEmpty {
                Text(verbatim: preparation.info)
                    .font(preparation.font.font)
                    .foregroundStyle(ink.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: preparation.literal)
                .font(preparation.font.font)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background { NativeSemanticSurfaceRenderer.prepare(preparation.surface) }
        .padding(.top, CGFloat(preparation.spacing.before))
        .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}

@MainActor
struct NativeSemanticRuleView: View {
    let preparation: NativeSemanticRulePreparation

    var body: some View {
        Rectangle()
            .fill(nativePaintColor(preparation.foreground.color))
            .frame(maxWidth: .infinity)
            .frame(height: 1)
            .accessibilityLabel("Thematic break")
            .padding(.top, CGFloat(preparation.spacing.before))
            .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}

@MainActor
struct NativeSemanticDisplayMathView: View {
    let preparation: NativeSemanticDisplayMathPreparation

    var body: some View {
        Text(verbatim: preparation.source)
            .font(preparation.font.font)
            .foregroundStyle(nativePaintColor(preparation.foreground.color))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CGFloat(preparation.spacing.before))
            .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}
