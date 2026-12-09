// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Disclosed limits of the NR09B.6c.3 semantic leaves. Each is a
/// visible preparation receipt, never a silent capability claim.
public enum NativeSemanticLeafIssue: Equatable, Sendable {
    /// The canonical pre inset is not part of the admitted vocabulary.
    case codeInsetNotProjected
    /// Display math is a rich-content role outside the V2 profile; local
    /// spacing reuses the admitted paragraph spacing.
    case displayMathSpacingFromParagraph
    /// Raw HTML is shown as its exact typed literal, never rendered.
    case rawHTMLShownAsSource
    /// Fixed two-em number gutter; no canonical endnote geometry yet.
    case endnoteGutterFixed
    /// No section heading/separator before the endnotes.
    case endnoteSectionChromeDeferred
    /// Reference/backlink activation belongs to NR09C.
    case endnoteNavigationDeferred
    /// NR09B.7c.2: a deferred leaf without a semantic presentation shows
    /// its inert text preview in the enclosing paragraph typography.
    case deferredShownAsTextPreview
}

/// NR09B.7c.2: one deferred leaf (custom block, refused note or refused
/// raw HTML inventory) as an explicit, visible inert text preview. The
/// original Markdown is retained; nothing is rendered or activated.
public struct NativeSemanticDeferredPreparation {
    public let blockID: PreparedNodeID
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let kind: DeferredBlockPreview.Kind
    public let label: String
    public let text: String
    public let font: NativeSemanticFontResolution
    public let foreground: SemanticForegroundValue
    public let spacing: SemanticLocalBlockSpacing
    public let diagnostics: [NativeSemanticLeafIssue]
}

/// One actual fenced or indented code block in the code role context.
/// Source bytes are conserved; no analysis or execution.
public struct NativeSemanticCodeBlockPreparation {
    public let blockID: PreparedNodeID
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let literal: String
    public let info: String
    /// Explicitly named math/mermaid fence in a display-math or diagram
    /// context; host-bound artwork may replace the literal (NR09B.7b.2).
    public let artifact: RichArtifactSource?
    public let font: NativeSemanticFontResolution
    public let foreground: SemanticForegroundValue
    public let surface: SemanticSurfacePaint
    public let spacing: SemanticLocalBlockSpacing
    public let diagnostics: [NativeSemanticLeafIssue]
    /// NR09E: the code role's line box and the donor's fixed `pre` inset.
    public let lineBox: NativeSemanticLineBox?
    public let insetPoints: Double
    /// NR09E: the displayed text; a fence's final line terminator is not a
    /// displayed empty line. `literal` keeps the exact source bytes.
    public var displayLiteral: String { nativeCodeDisplayText(literal) }
}

/// NR09E: drop exactly one final line terminator for display only.
func nativeCodeDisplayText(_ literal: String) -> String {
    if literal.hasSuffix("\r\n") { return String(literal.dropLast(2)) }
    if literal.hasSuffix("\n") || literal.hasSuffix("\r") { return String(literal.dropLast()) }
    return literal
}

func nativeCodeDisplayText(_ text: AttributedString) -> AttributedString {
    var value = text
    let characters = value.characters
    guard let last = characters.last, last.isNewline else { return value }
    value.removeSubrange(characters.index(before: characters.endIndex)..<characters.endIndex)
    return value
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
    /// Exact typed formula identity for host-bound artwork (NR09B.7b.2).
    public let artifact: RichArtifactSource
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

    /// NR09E: the donor's fixed `main pre { padding: 16px }`.
    static let codeInset = 16.0

    private static func codeLineBox(selection: SemanticStyleSelection, rolePath: [Role],
        font: NativeSemanticFontResolution) -> NativeSemanticLineBox? {
        guard let leading = SemanticGeometryProjection.leading(selection: selection, rolePath: rolePath)
        else { return nil }
        return NativeSemanticVerticalRenderer.lineBox(font: font.font,
            pointSize: font.plan.pointSize, ratio: leading.ratio)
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
        // NR09B.7b.1/7b.2: highlights and rich artwork bind at presentation
        // (NativeSemanticCodeHighlights, NativeSemanticRichArtwork).
        let artifact = path.last == .displayMath || path.last == .diagram ? RichArtifactSource(code: code) : nil
        return .init(blockID: block.id, rolePath: path, literal: code.literal, info: code.info,
            artifact: artifact, font: font, foreground: foreground, surface: surface, spacing: spacing,
            diagnostics: [.codeInsetNotProjected],
            lineBox: codeLineBox(selection: selection, rolePath: path, font: font), insetPoints: codeInset)
    }

    /// Exact typed raw HTML block literal in code typography and surface.
    /// The block keeps its actual unsupported-content role path; the code
    /// context is a presentation choice, not a role claim. No HTML authority.
    public static func prepareRawHTML(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection
    ) -> NativeSemanticCodeBlockPreparation? {
        guard case .deferred(let preview) = block.content, preview.kind == .rawHTML,
              block.id.revision == context.revision,
              let source = context.rawHTMLSource(for: block.id), source.placement == .block,
              let path = context.rolePath(for: block.id), path.last == .unsupportedContent else { return nil }
        let codePath = Array(path.dropLast()) + [.code]
        guard let font = font(selection: selection, rolePath: codePath),
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: codePath),
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .code),
              validSpacing(spacing) else { return nil }
        let surface = SemanticPaintProjection.surface(selection: selection, role: .code)
        switch surface {
        case .outsideProfile, .reserved, .notApplicable: return nil
        default: break
        }
        return .init(blockID: block.id, rolePath: path, literal: source.source, info: "",
            artifact: nil, font: font, foreground: foreground, surface: surface, spacing: spacing,
            diagnostics: [.codeInsetNotProjected, .rawHTMLShownAsSource],
            lineBox: codeLineBox(selection: selection, rolePath: codePath, font: font), insetPoints: codeInset)
    }

    /// Inert text preview of any deferred leaf in the enclosing paragraph
    /// typography and ink; no rich rendering, links or resource access.
    public static func prepareDeferred(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection
    ) -> NativeSemanticDeferredPreparation? {
        guard case .deferred(let preview) = block.content,
              block.id.revision == context.revision,
              let path = context.rolePath(for: block.id), !path.isEmpty else { return nil }
        let paragraphPath = Array(path.dropLast()) + [.paragraph]
        guard let font = font(selection: selection, rolePath: paragraphPath),
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: paragraphPath),
              let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: .paragraph),
              validSpacing(spacing) else { return nil }
        return .init(blockID: block.id, rolePath: path, kind: preview.kind,
            label: preview.kind.label + " · Text preview only", text: preview.text,
            font: font, foreground: foreground, spacing: spacing,
            diagnostics: [.deferredShownAsTextPreview])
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
        return .init(blockID: block.id, rolePath: path,
            artifact: .init(kind: .mathDisplay, source: formula.literal), source: formula.fallback,
            font: font, foreground: foreground, spacing: spacing,
            diagnostics: [.displayMathSpacingFromParagraph])
    }
}

/// Code literal on its geometry-owned surface. No analysis in body.
@MainActor
struct NativeSemanticCodeBlockView: View {
    let preparation: NativeSemanticCodeBlockPreparation
    @Environment(\.nativeSemanticCodeHighlights) private var highlights
    @Environment(\.nativeSemanticBlockArtwork) private var artwork
    @Environment(\.nativeDiagramLayout) private var diagramLayout

    @ViewBuilder var body: some View {
        switch preparation.artifact.flatMap({ artwork?.resolution(for: preparation.blockID, source: $0) }) {
        case .ready(let art)?:
            Group {
                if art.request.content.kind == .mermaid {
                    NativeDiagramView(artwork: art, layout: diagramLayout)
                } else {
                    NativeRichPDFView(artwork: art)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, CGFloat(preparation.spacing.before))
            .padding(.bottom, CGFloat(preparation.spacing.after))
        case .failed(_, let diagnostic)?:
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: String(diagnostic.prefix(500)))
                    .font(.caption).foregroundStyle(.secondary)
                literal
            }
        case nil:
            literal
        }
    }

    @ViewBuilder private var literal: some View {
        let ink = nativePaintColor(preparation.foreground.color)
        VStack(alignment: .leading, spacing: 8) {
            if !preparation.info.isEmpty {
                Text(verbatim: preparation.info)
                    .font(preparation.font.font)
                    .foregroundStyle(ink.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Group {
                if let highlighted = highlights?.highlighted(preparation) {
                    Text(nativeCodeDisplayText(highlighted))
                } else {
                    Text(verbatim: preparation.displayLiteral)
                        .font(preparation.font.font)
                        .foregroundStyle(ink)
                }
            }
            .lineSpacing(CGFloat(preparation.lineBox?.lineSpacingPoints ?? 0))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, CGFloat(preparation.lineBox?.halfLeadingPoints ?? 0))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CGFloat(preparation.insetPoints))
        .background { NativeSemanticSurfaceRenderer.prepare(preparation.surface) }
        .padding(.top, CGFloat(preparation.spacing.before))
        .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}

@MainActor
struct NativeSemanticDeferredView: View {
    let preparation: NativeSemanticDeferredPreparation
    @Environment(\.nativeSemanticStrings) private var strings

    var body: some View {
        let ink = nativePaintColor(preparation.foreground.color)
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: preparation.label)
                .font(preparation.font.font.weight(.semibold))
            if !preparation.text.isEmpty {
                Text(verbatim: preparation.text)
                    .font(preparation.font.font)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: strings.originalSourceRetained)
                .font(preparation.font.font.italic())
        }
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .padding(.top, CGFloat(preparation.spacing.before))
        .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}

@MainActor
struct NativeSemanticRuleView: View {
    let preparation: NativeSemanticRulePreparation
    @Environment(\.nativeSemanticStrings) private var strings

    var body: some View {
        Rectangle()
            .fill(nativePaintColor(preparation.foreground.color))
            .frame(maxWidth: .infinity)
            .frame(height: 1)
            .accessibilityLabel(Text(verbatim: strings.thematicBreak))
            .padding(.top, CGFloat(preparation.spacing.before))
            .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}

@MainActor
struct NativeSemanticDisplayMathView: View {
    let preparation: NativeSemanticDisplayMathPreparation
    @Environment(\.nativeSemanticBlockArtwork) private var artwork

    @ViewBuilder var body: some View {
        switch artwork?.resolution(for: preparation.blockID, source: preparation.artifact) {
        case .ready(let art)?:
            NativeRichPDFView(artwork: art)
                .frame(maxWidth: .infinity)
                .padding(.top, CGFloat(preparation.spacing.before))
                .padding(.bottom, CGFloat(preparation.spacing.after))
        case .failed(_, let diagnostic)?:
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: String(diagnostic.prefix(500)))
                    .font(.caption).foregroundStyle(.secondary)
                source
            }
        case nil:
            source
        }
    }

    @ViewBuilder private var source: some View {
        Text(verbatim: preparation.source)
            .font(preparation.font.font)
            .foregroundStyle(nativePaintColor(preparation.foreground.color))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, CGFloat(preparation.spacing.before))
            .padding(.bottom, CGFloat(preparation.spacing.after))
    }
}


/// One validated numbered endnote: number gutter plus its retained body
/// sequence, prepared at the remaining width by the sequence renderer.
public struct NativeSemanticEndnotePlacement {
    public let blockID: PreparedNodeID
    public let number: Int
    public let sequence: SemanticBlockSequenceID
    public let availableWidth: Double
    public let gutterWidth: Double
    public var childWidth: Double { availableWidth - gutterWidth }
    public let font: NativeSemanticFontResolution
    public let foreground: SemanticForegroundValue
    public let diagnostics: [NativeSemanticLeafIssue]
}

extension NativeSemanticEndnotePlacement {
    /// NR09C.3: the same placement with host navigation bound.
    func navigationBound() -> Self {
        .init(blockID: blockID, number: number, sequence: sequence,
            availableWidth: availableWidth, gutterWidth: gutterWidth, font: font,
            foreground: foreground, diagnostics: diagnostics.filter { $0 != .endnoteNavigationDeferred })
    }
}

@MainActor
public enum NativeSemanticEndnoteRenderer {
    public static func prepare(_ block: BlockDisplayProjection, number: Int,
        sequence: SemanticBlockSequenceID, rolePath: [SemanticStyleContract.DocumentStyleRole],
        selection: SemanticStyleSelection, availableWidth: Double) -> NativeSemanticEndnotePlacement? {
        guard case .deferred(let preview) = block.content, preview.kind == .footnote,
              number > 0, sequence == .footnote(block.id), rolePath.last == .footnote,
              availableWidth.isFinite, availableWidth > 0 else { return nil }
        let installed = NativeSemanticFontResolver.installedFamilies()
        guard let value = SemanticTypographyProjection.resolve(selection: selection, rolePath: rolePath),
              let plan = SemanticNativeFontPlan.resolve(value, availableFamilies: installed),
              let font = NativeSemanticFontResolver.resolve(plan, installed: installed),
              let foreground = SemanticPaintProjection.foreground(selection: selection, rolePath: rolePath)
        else { return nil }
        let gutter = font.plan.pointSize * 2
        guard gutter.isFinite, gutter > 0, availableWidth - gutter > 0 else { return nil }
        return .init(blockID: block.id, number: number, sequence: sequence,
            availableWidth: availableWidth, gutterWidth: gutter, font: font, foreground: foreground,
            diagnostics: [.endnoteGutterFixed, .endnoteSectionChromeDeferred, .endnoteNavigationDeferred])
    }
}

@MainActor
struct NativeSemanticEndnoteView<Content: View>: View {
    let preparation: NativeSemanticEndnotePlacement
    let content: (SemanticBlockSequenceID) -> Content
    @Environment(\.nativeSemanticNotes) private var notes
    @Environment(\.nativeSemanticStrings) private var strings

    init(preparation: NativeSemanticEndnotePlacement,
         @ViewBuilder content: @escaping (SemanticBlockSequenceID) -> Content) {
        self.preparation = preparation
        self.content = content
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(verbatim: "\(preparation.number).")
                .font(preparation.font.font)
                .foregroundStyle(nativePaintColor(preparation.foreground.color))
                .frame(width: CGFloat(preparation.gutterWidth), alignment: .leading)
                .accessibilityLabel(Text(verbatim: strings.footnote(number: preparation.number)))
            VStack(alignment: .leading, spacing: 0) {
                content(preparation.sequence)
                backlinks
            }
        }
        .frame(width: CGFloat(preparation.availableWidth), alignment: .leading)
    }

    /// NR09C.3: one backlink per actual reference, only with a navigator.
    @ViewBuilder private var backlinks: some View {
        let requests = notes?.backlinks(forNote: preparation.blockID) ?? []
        if !requests.isEmpty {
            HStack(spacing: 8) {
                ForEach(requests, id: \.self) { request in
                    if case .reference(let number, let ordinal, _) = request {
                        Button {
                            notes?.reveal(request)
                        } label: {
                            Text(verbatim: requests.count > 1 ? "\u{21A9}\u{FE0E}\(ordinal)" : "\u{21A9}\u{FE0E}")
                                .font(preparation.font.font)
                                .foregroundStyle(nativePaintColor(preparation.foreground.color))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(verbatim:
                            strings.backlink(number: number, ordinal: ordinal, of: requests.count)))
                    }
                }
            }
        }
    }
}
