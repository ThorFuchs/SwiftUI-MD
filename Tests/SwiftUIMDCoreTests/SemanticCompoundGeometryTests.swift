// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftGFM
import SwiftUIMDCore
import Testing

private typealias CC = SemanticStyleContract

private func compoundSelection(profile: CC.ThemeRoleProfile = .markdownV2,
    mode: CC.ResolvedThemeColorMode = .light, percent: Int = 100,
    explicitTaskGap: Bool = true, nestedAfter: Double? = nil,
    explicitQuote: Bool = false) throws -> SemanticStyleSelection {
    func px(_ n: Double) -> CC.ResolvedLength { .init(value: n, unit: .px)! }
    func rem(_ n: Double) -> CC.ResolvedLength { .init(value: n, unit: .rem)! }
    func color(_ hex: String) -> CC.ResolvedThemeColor { .init(hex: hex)! }
    let leading = CC.ResolvedLeading(ratio: 1.5)!
    func resolved(_ mode: CC.ResolvedThemeColorMode) -> CC.ResolvedThemeMode {
        let dark = mode == .dark
        let paper = color(dark ? "#101010" : "#FFFFFF")
        let ink = color(dark ? "#EEEEEE" : "#111111")
        let accent = color(dark ? "#99BBDD" : "#225577")
        let styles: [CC.ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink,
                size: px(20), layout: .init(leading: leading))
            case .quote: return .init(role: role, foreground: color("#336644"),
                surface: explicitQuote ? .linearTwoStop(paper, accent, degrees: -35) : nil,
                layout: .init(before: rem(0.5), after: px(0)))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .orderedList: return .init(role: role, layout: .init(
                before: px(0), after: rem(0.75), indent: rem(2.5), markerPosition: .inside))
            case .unorderedList: return .init(role: role, layout: .init(after: nestedAfter.map(px)))
            case .listItem: return .init(role: role, font: .arial, foreground: color("#663311"),
                layout: .init(itemSpacing: rem(0.5)))
            case .taskListItem: return .init(role: role, layout: .init(
                itemSpacing: explicitTaskGap ? px(0) : nil))
            case .unorderedMarker: return .init(role: role, marker: .circle)
            case .orderedMarker: return .init(role: role, font: .menlo, foreground: accent,
                size: px(16), text: .init(weight: .bold), marker: .upperRoman)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent,
                layout: .init(before: px(0), after: px(8)))
            case .checkedMarker: return .init(role: role, foreground: accent, size: px(16),
                surface: .linearTwoStop(paper, accent, degrees: 45))
            case .uncheckedMarker: return .init(role: role, foreground: ink, size: px(12),
                surface: .solid(paper))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: accent, code: paper, layout: .init(leading: leading, measure: px(720),
                paragraphSpacing: dark ? px(24) : rem(1.25)), styles: styles)
    }
    let theme = CC.ResolvedDocumentTheme(identity: .init(
        id: UUID(uuidString: "27F4DC93-7117-45F5-9530-C4B2818F1F64")!,
        revision: 1, name: "NR09B.6a compound witness"),
        profile: profile, light: resolved(.light), dark: resolved(.dark), diagnostics: [])
    return try SemanticStyleSelection(snapshot: .init(encodedTheme: JSONEncoder().encode(theme)),
        mode: mode, adjustments: .init(textPercent: percent))
}

private func compoundInput(_ source: String) throws
    -> (PreparedDisplayDocument, BlockDisplayProjection, SemanticRoleContextIndex) {
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source, mathRecognition: .enabled))
    let block = try #require(doc.blocks.first)
    return (doc, block, SemanticRoleContextIndex(doc))
}

@Test func nr09bCompoundOrderedTasksConserveOrdinalAndExplicitMarkerRequests() throws {
    let source = "7. [x] checked\n8. [ ] unchecked\n9. ordinary\n"
    let (doc, block, context) = try compoundInput(source)
    guard case .list(let list) = block.content else { Issue.record("Expected list"); return }
    let selection = try compoundSelection(percent: 125)
    let projected = try #require(SemanticCompoundGeometry.list(block, context: context, selection: selection))
    #expect(projected.blockID == block.id && projected.role == .orderedList)
    #expect(projected.tight == list.tight)
    #expect(projected.indent == 40 && projected.markerPosition == .inside)
    #expect(projected.spacing.before == 0 && projected.spacing.after == 12)
    #expect(projected.items.map(\.id) == list.items.map(\.id))
    #expect(projected.items.map(\.childIDs) == list.items.map { $0.blocks.map(\.id) })
    #expect(projected.items.map(\.originalMarker.text) == ["7.", "8.", "9."])
    #expect(projected.items.map(\.checked) == [true, false, nil])
    #expect(projected.items.map(\.gapBefore) == [0, 0, 8])
    let checked = try #require(projected.items.first)
    let unchecked = try #require(projected.items.dropFirst().first)
    let ordinary = try #require(projected.items.last)
    #expect(checked.ordinaryMarker == nil && unchecked.ordinaryMarker == nil)
    let paper = CC.ResolvedThemeColor(hex: "#FFFFFF")!
    let accent = CC.ResolvedThemeColor(hex: "#225577")!
    let ink = CC.ResolvedThemeColor(hex: "#111111")!
    #expect(checked.taskMarker == .styled(checked: true, size: 20, foreground: accent,
        surface: .explicit(.linearTwoStop(paper, accent, degrees: 45))))
    #expect(unchecked.taskMarker == .styled(checked: false, size: 15, foreground: ink,
        surface: .explicit(.solid(paper))))
    #expect(ordinary.taskMarker == nil)
    let marker = try #require(ordinary.ordinaryMarker)
    #expect(marker.kind == .upperRoman)
    #expect(marker.typography.font == .menlo && marker.typography.logicalFontPixels == 20)
    #expect(marker.typography.weight == 700)
    #expect(marker.foreground.sourceRole == .orderedMarker && marker.foreground.color == accent)
    #expect(Array(doc.document.source.utf8) == Array(source.utf8))
}

@Test func nr09bCompoundTaskGapDefaultsAndV1CompatibilityRemainExplicit() throws {
    let (_, block, context) = try compoundInput("7. [x] checked\n8. [ ] unchecked\n9. ordinary\n")
    let nilTask = try compoundSelection(explicitTaskGap: false)
    let modern = try #require(SemanticCompoundGeometry.list(block, context: context, selection: nilTask))
    // Pinned donor task sibling rule emits 4px when its own gap is nil.
    #expect(modern.items.map(\.gapBefore) == [0, 4, 8])
    let v1 = try compoundSelection(profile: .markdownV1)
    let legacy = try #require(SemanticCompoundGeometry.list(block, context: context, selection: v1))
    #expect(legacy.items.map(\.gapBefore) == [0, 8, 8])
    #expect(legacy.items.allSatisfy { $0.ordinaryMarker != nil })
    #expect(legacy.items.first?.taskMarker == .legacy(checked: true))
    #expect(legacy.items.dropFirst().first?.taskMarker == .legacy(checked: false))
    #expect(legacy.items.last?.taskMarker == nil)
    let (_, bullet, bulletContext) = try compoundInput("- [x] done\n- ordinary\n")
    let oldBullet = try #require(SemanticCompoundGeometry.list(bullet, context: bulletContext, selection: v1))
    #expect(oldBullet.items.first?.ordinaryMarker == nil)
    #expect(oldBullet.items.first?.taskMarker == .legacy(checked: true))
}

@Test func nr09bCompoundNestedListDefaultsDoNotEraseExplicitAfterOrScaleIndent() throws {
    let source = "8. first\n   - [x] done\n   - [ ] todo\n9. second\n"
    let (doc, block, context) = try compoundInput(source)
    guard case .list(let parent) = block.content else { Issue.record("Expected parent"); return }
    let first = try #require(parent.items.first)
    let nested = try #require(first.blocks.first { if case .list = $0.content { true } else { false } })
    let selection = try compoundSelection(explicitTaskGap: false)
    let result = try #require(SemanticCompoundGeometry.list(nested, context: context, selection: selection))
    #expect(result.blockID == nested.id && result.role == .unorderedList)
    #expect(result.indent == 24 && result.markerPosition == .outside)
    #expect(result.spacing.before == 0 && result.spacing.after == 0)
    #expect(result.items.map(\.checked) == [true, false])
    #expect(result.items.map(\.gapBefore) == [0, 4])
    for percent in [85, 135] {
        let selected = try compoundSelection(percent: percent, nestedAfter: 6)
        let explicit = try #require(SemanticCompoundGeometry.list(nested, context: context, selection: selected))
        #expect(explicit.indent == 24 && explicit.spacing.after == 6)
    }
    let (_, outer, outerContext) = try compoundInput("- first\n\n- second\n")
    let loose = try #require(SemanticCompoundGeometry.list(outer, context: outerContext, selection: selection))
    #expect(!loose.tight)
    #expect(loose.spacing.after == 20 && loose.items.map(\.gapBefore) == [0, 8])
    #expect(Array(doc.document.source.utf8) == Array(source.utf8))
}

@Test func nr09bCompoundQuoteOwnsSurfaceAndRailAndRejectsForeignContext() throws {
    let source = "> Intro\n>\n> > Inner\n"
    let (doc, block, context) = try compoundInput(source)
    guard case .quote(let children) = block.content else { Issue.record("Expected quote"); return }
    let selection = try compoundSelection(mode: .dark, percent: 135, explicitQuote: true)
    let result = try #require(SemanticCompoundGeometry.quote(block, context: context, selection: selection))
    let paper = CC.ResolvedThemeColor(hex: "#101010")!
    let accent = CC.ResolvedThemeColor(hex: "#99BBDD")!
    #expect(result.blockID == block.id && result.childIDs == children.map(\.id))
    #expect(result.spacing.before == 8 && result.spacing.after == 0)
    #expect(result.railWidth == 3 && result.railColor == accent)
    #expect(result.paddingStart == 16 && result.paddingEnd == 0 && result.paddingBlock == 8)
    #expect(result.surface == .explicit(.linearTwoStop(paper, accent, degrees: -35)))
    let defaultSelection = try compoundSelection(mode: .dark)
    let defaultQuote = try #require(SemanticCompoundGeometry.quote(block, context: context, selection: defaultSelection))
    #expect(defaultQuote.surface == .paletteDefault(paper))
    let inner = try #require(children.first { if case .quote = $0.content { true } else { false } })
    let innerResult = try #require(SemanticCompoundGeometry.quote(inner, context: context, selection: selection))
    #expect(innerResult.blockID == inner.id && innerResult.blockID != result.blockID)
    let (_, _, foreignContext) = try compoundInput(source)
    #expect(SemanticCompoundGeometry.quote(block, context: foreignContext, selection: selection) == nil)
    #expect(SemanticCompoundGeometry.list(block, context: context, selection: selection) == nil)
    let (_, list, listContext) = try compoundInput("- one\n")
    #expect(SemanticCompoundGeometry.quote(list, context: listContext, selection: selection) == nil)
    #expect(SemanticCompoundGeometry.list(list, context: foreignContext, selection: selection) == nil)
    #expect(Array(doc.document.source.utf8) == Array(source.utf8))
}
