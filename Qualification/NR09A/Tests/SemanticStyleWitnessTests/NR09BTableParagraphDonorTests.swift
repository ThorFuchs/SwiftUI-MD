// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias SC = SemanticStyleContract

// Build donor-model values, transfer the actual encoded snapshot, and
// inspect actual pinned CSS emission. Not measured WebKit layout.
private func tableDonorTheme(profile: ThemeRoleProfile = .markdownV2,
    fixedMeasure: Bool = true, explicitCell: Bool = false) -> ResolvedDocumentTheme {
    func px(_ n: Double) -> ResolvedLength { .init(value: n, unit: .px)! }
    func rem(_ n: Double) -> ResolvedLength { .init(value: n, unit: .rem)! }
    func color(_ hex: String) -> ResolvedThemeColor { .init(hex: hex)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func resolved(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let dark = mode == .dark
        let paper = color(dark ? "#101010" : "#FFFFFF")
        let ink = color(dark ? "#EEEEEE" : "#111111")
        let accent = color(dark ? "#99BBDD" : "#225577")
        let rule = color(dark ? "#667788" : "#445566")
        let fill = color(dark ? "#303030" : "#EEEEEE")
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink,
                size: px(20), layout: .init(leading: leading))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent, layout: .init(before: px(0), after: px(8)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink, size: px(16), surface: .solid(paper))
            case .table: return .init(role: role, surface: .solid(fill), layout: .init(
                before: rem(0.5), after: px(0), measure: fixedMeasure ? rem(30) : nil))
            case .tableHeaderRow: return .init(role: role, foreground: accent, surface: .solid(paper))
            case .tableHeader: return .init(role: role, surface: .solid(fill))
            case .tableBodyRow: return .init(role: role, foreground: accent,
                surface: .linearTwoStop(paper, accent, degrees: -35))
            case .tableBodyCell: return .init(role: role,
                foreground: explicitCell ? ink : nil, surface: explicitCell ? .solid(paper) : nil)
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: rule, code: fill, layout: .init(leading: leading, measure: px(720),
                paragraphSpacing: px(20)), styles: styles)
    }
    let theme = ResolvedDocumentTheme(identity: .init(
        id: UUID(uuidString: "E9107E07-0DAB-4F55-8637-381187C6755A")!,
        revision: 1, name: "NR09B.6b.1 table witness"), profile: profile,
        light: resolved(.light), dark: resolved(.dark), diagnostics: [])
    return theme
}


private func horizontalDonorTheme(profile: ThemeRoleProfile = .markdownV2,
    paragraphAlignment: StyleAlignment? = .center, indent: Double? = 1.25,
    listAlignment: StyleAlignment? = .end, taskAlignment: StyleAlignment? = .start) -> ResolvedDocumentTheme {
    func px(_ n: Double) -> ResolvedLength { .init(value: n, unit: .px)! }
    func rem(_ n: Double) -> ResolvedLength { .init(value: n, unit: .rem)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let paper = ResolvedThemeColor(hex: "#FFFFFF")!
        let ink = ResolvedThemeColor(hex: "#111111")!
        let accent = ResolvedThemeColor(hex: "#225577")!
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .monospace, foreground: ink,
                size: px(20), layout: .init(leading: leading))
            case .paragraph: return .init(role: role, layout: .init(
                alignment: paragraphAlignment, firstLineIndent: indent.map(rem)))
            case .listItem: return .init(role: role, layout: .init(alignment: listAlignment))
            case .taskListItem: return .init(role: role, layout: .init(alignment: taskAlignment))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .link: return .init(role: role, foreground: accent)
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .monospace, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent, layout: .init(before: px(0), after: px(8)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink, size: px(16), surface: .solid(paper))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink, rule: accent,
            code: paper, layout: .init(leading: leading, measure: px(720), paragraphSpacing: px(20)), styles: styles)
    }
    let theme = ResolvedDocumentTheme(identity: .init(
        id: UUID(uuidString: "042E692E-AB61-4784-B7AF-20557E29CB3B")!, revision: 1,
        name: "NR09B.6b.3 horizontal witness"), profile: profile,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
    return theme
}




private func followupRules(_ css: String, _ selector: String) -> [String] {
    css.split(separator: "\n").filter { $0.hasPrefix(selector + " { ") }.map(String.init)
}

private func followupRule(_ css: String, _ selector: String) throws -> String {
    try #require(followupRules(css, selector).last)
}

@Test func nr09bActualDonorTableLayersAndWidthAreConserved() throws {
    let source = "| L | C | R |\n| :--- | :---: | ---: |\n| a | | b |\n| c | d | e |\n| f | g | h |\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let block = try #require(doc.blocks.first)
    let index = SemanticRoleContextIndex(doc)
    let body = "main table > tbody > tr"
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        for fixed in [false, true] {
            for explicit in [false, true] {
                let theme = tableDonorTheme(profile: profile, fixedMeasure: fixed, explicitCell: explicit)
                let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
                for mode in [ResolvedThemeColorMode.light, .dark] {
                    let mapped = try #require(SC.ResolvedThemeColorMode(rawValue: mode.rawValue))
                    for percent in [85, 135] {
                        let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mapped,
                            adjustments: .init(textPercent: percent))
                        let css = try ReaderThemeCSSProjector.project(theme, mode: mode,
                            adjustments: .init(textPercent: percent)).stylesheet
                        let value = try #require(SemanticTableProjection.prepare(block, context: index, selection: selection))
                        #expect(value.columns == [.left, .center, .right])
                        #expect(value.rows.map(\.bodyOrdinal) == [nil, 1, 2, 3])
                        let header = try followupRule(css, "main th")
                        #expect(header.contains("font-weight: 700;"))
                        #expect(value.cellPaddingBlock == 8 && value.cellPaddingInline == 9.6)
                        if profile == .markdownV1 {
                            #expect(followupRules(css, body + ":nth-child(odd)").isEmpty)
                            #expect(value.width == .legacyIntrinsic && value.spacing == nil)
                            #expect(value.rows.dropFirst().allSatisfy { $0.surface == .outsideProfile })
                            continue
                        }
                        let table = try followupRule(css, "main table")
                        let row = try followupRule(css, body)
                        let odd = try followupRule(css, body + ":nth-child(odd)")
                        let cell = try followupRule(css, body + " > td")
                        let padding = try followupRule(css, "main table :is(th, td)")
                        let palette = theme.mode(mode)
                        #expect(table.contains("width: " + (fixed ? "min(100%, 30rem)" : "100%") + ";"))
                        #expect(table.contains("margin-block-start: 0.5rem;"))
                        #expect(table.contains("margin-block-end: 0px;"))
                        #expect(table.contains("border-width: 1px;"))
                        #expect(row.contains("background: transparent;"))
                        #expect(row.contains("color: " + palette.accent.hex + ";"))
                        #expect(odd.contains("linear-gradient(55deg,"))
                        #expect(cell.contains("background: " + (explicit ? palette.paper.hex : "transparent") + ";"))
                        #expect(padding.contains("padding: 8px 9.6px;"))
                        for alignment in ["left", "center", "right"] {
                            let rule = try followupRule(css, "main table :is(th, td)[align=\"" + alignment + "\"]")
                            #expect(rule.contains("text-align: " + alignment + ";"))
                        }
                        #expect(value.width == (fixed ? .maximumLogicalPixels(480) : .fillAvailable))
                        #expect(value.spacing?.before == 8 && value.spacing?.after == 0)
                        try #require(value.rows.count == 4)
                        #expect(value.rows[1].surface == value.rows[3].surface)
                        #expect(value.rows[2].surface == .transparent)
                        #expect(value.rows[2].declaredSurface == value.rows[1].declaredSurface)
                        #expect(value.rows[2].cells.allSatisfy {
                            $0.foreground.sourceRole == (explicit ? .tableBodyCell : .tableBodyRow)
                        })
                    }
                }
            }
        }
    }
}

@Test func nr09bActualDonorParagraphAlignmentAndIndentAreContextual() throws {
    let source = "Paragraph\n\n- first\n\n  > nested\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let index = SemanticRoleContextIndex(doc)
    let para = try #require(doc.blocks.first)
    let listBlock = try #require(doc.blocks.first { if case .list = $0.content { true } else { false } })
    guard case .list(let list) = listBlock.content else { Issue.record("Expected list"); return }
    let item = try #require(list.items.first)
    let direct = try #require(item.blocks.first)
    let quote = try #require(item.blocks.first { if case .quote = $0.content { true } else { false } })
    guard case .quote(let children) = quote.content else { Issue.record("Expected quote"); return }
    let nested = try #require(children.first)
    for alignment: StyleAlignment? in [nil, .start, .center, .end, .justify] {
        for indent: Double? in [nil, 0, 1.25] {
            for parent: StyleAlignment? in [nil, .end] {
                let theme = horizontalDonorTheme(paragraphAlignment: alignment, indent: indent, listAlignment: parent)
                let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
                let selection = try SemanticStyleSelection(snapshot: snapshot, mode: .light,
                    adjustments: .init(textPercent: 135))
                let css = try ReaderThemeCSSProjector.project(theme, mode: .light,
                    adjustments: .init(textPercent: 135)).stylesheet
                let p = try followupRule(css, "main p")
                let directRule = try followupRule(css, "main li > p")
                if let alignment {
                    #expect(p.contains("text-align: " + alignment.rawValue + ";"))
                } else {
                    #expect(!p.contains("text-align:"))
                }
                let expectedIndent = indent == nil ? "inherit" : indent == 0 ? "0rem" : "1.25rem"
                #expect(p.contains("text-indent: " + expectedIndent + ";"))
                #expect(directRule.contains("text-indent: 0px;"))
                #expect(directRule.contains("text-align: inherit;") == (parent != nil))
                let ordinary = try #require(SemanticParagraphHorizontalProjection.prepare(para, context: index, selection: selection))
                let actualDirect = try #require(SemanticParagraphHorizontalProjection.prepare(direct, context: index, selection: selection))
                let actualNested = try #require(SemanticParagraphHorizontalProjection.prepare(nested, context: index, selection: selection))
                let mapped = alignment.flatMap { SC.StyleAlignment(rawValue: $0.rawValue) }
                #expect(ordinary.alignment == (mapped ?? .start))
                #expect(ordinary.firstLineIndent == (indent ?? 0) * 16)
                #expect(actualDirect.firstLineIndent == 0 && actualDirect.indentSource == .directListParagraph)
                #expect(actualDirect.alignment == (parent == nil ? mapped ?? .start : .end))
                #expect(actualNested.firstLineIndent == (indent ?? 0) * 16)
                #expect(actualNested.alignment == (mapped ?? (parent == nil ? .start : .end)))
            }
        }
    }
}
