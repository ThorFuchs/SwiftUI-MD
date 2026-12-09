// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias CC = SemanticStyleContract

// Independent donor-model encoding and actual CSS emission; no CSS execution.
private func compoundDonorTheme(profile: ThemeRoleProfile = .markdownV2,
    explicitTaskGap: Bool = true, nestedAfter: Double? = nil,
    explicitQuote: Bool = false) -> ResolvedDocumentTheme {
    func px(_ n: Double) -> ResolvedLength { .init(value: n, unit: .px)! }
    func rem(_ n: Double) -> ResolvedLength { .init(value: n, unit: .rem)! }
    func color(_ hex: String) -> ResolvedThemeColor { .init(hex: hex)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func resolved(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let dark = mode == .dark
        let paper = color(dark ? "#101010" : "#FFFFFF")
        let ink = color(dark ? "#EEEEEE" : "#111111")
        let accent = color(dark ? "#99BBDD" : "#225577")
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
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
    let theme = ResolvedDocumentTheme(identity: .init(
        id: UUID(uuidString: "27F4DC93-7117-45F5-9530-C4B2818F1F64")!,
        revision: 1, name: "NR09B.6a compound witness"),
        profile: profile, light: resolved(.light), dark: resolved(.dark), diagnostics: [])
    return theme
}



private func compoundRules(_ css: String, _ selector: String) -> [String] {
    css.split(separator: "\n").filter { $0.hasPrefix(selector + " { ") }.map(String.init)
}
private func compoundRule(_ css: String, _ selector: String) throws -> String {
    try #require(compoundRules(css, selector).first)
}

@Test func nr09bActualDonorCompoundListAndTaskDeclarationsAreConserved() throws {
    let source = "7. [x] checked\n8. [ ] unchecked\n9. ordinary\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let block = try #require(doc.blocks.first)
    let index = SemanticRoleContextIndex(doc)
    let ordinarySelector = #"main ol > li:not(:where(.task-list-item, [data-task], :has(> input[type="checkbox"], > p > input[type="checkbox"])))"#
    let taskCondition = #":is(.task-list-item, [data-task], :has(> input[type="checkbox"][disabled], > p > input[type="checkbox"][disabled]))"#
    let checkedSelector = #"main :is(li > input[type="checkbox"][disabled], li > p > input[type="checkbox"][disabled]):checked"#
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        for explicit in [false, true] {
            let theme = compoundDonorTheme(profile: profile, explicitTaskGap: explicit)
            let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
            for mode in [ResolvedThemeColorMode.light, .dark] {
                let mapped = try #require(CC.ResolvedThemeColorMode(rawValue: mode.rawValue))
                let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mapped,
                    adjustments: .init(textPercent: 125))
                let css = try ReaderThemeCSSProjector.project(theme, mode: mode,
                    adjustments: .init(textPercent: 125)).stylesheet
                let ol = try compoundRule(css, "main ol")
                let ordinary = try compoundRule(css, ordinarySelector)
                let marker = try compoundRule(css, ordinarySelector + "::marker")
                let gap = try compoundRule(css, "main li + li")
                #expect(ol.contains("padding-inline-start: 2.5rem;"))
                #expect(ol.contains("margin-block-end: 0.75rem;"))
                #expect(ordinary.contains("list-style-type: upper-roman;"))
                #expect(ordinary.contains("list-style-position: inside;"))
                #expect(marker.contains("font-size: 20px;"))
                #expect(marker.contains("font-weight: 700;"))
                #expect(gap.contains("margin-block-start: 0.5rem;"))
                let actual = try #require(SemanticCompoundGeometry.list(block, context: index, selection: selection))
                #expect(actual.indent == 40 && actual.spacing.after == 12)
                #expect(actual.items.map(\.originalMarker.text) == ["7.", "8.", "9."])
                let last = try #require(actual.items.last?.ordinaryMarker)
                #expect(last.kind == .upperRoman && last.typography.logicalFontPixels == 20)
                if profile == .markdownV2 {
                    let taskGap = try compoundRule(css, "main li + li" + taskCondition)
                    let checked = try compoundRule(css, checkedSelector)
                    #expect(taskGap.contains("margin-block-start: " + (explicit ? "0px" : "4px") + ";"))
                    #expect(checked.contains("font-size: 20px;"))
                    #expect(checked.contains("pointer-events: none;"))
                    #expect(checked.contains("linear-gradient(135deg,"))
                    #expect(actual.items.map(\.gapBefore) == [0, explicit ? 0 : 4, 8])
                    #expect(actual.items.first?.ordinaryMarker == nil)
                    let first = try #require(actual.items.first?.taskMarker)
                    guard case .styled(let state, let size, _, _) = first else {
                        Issue.record("Expected styled task marker"); return
                    }
                    #expect(state && size == 20)
                } else {
                    // Native v1 compatibility retains ordered counters with
                    // legacy checkboxes; CSS emission is not native parity.
                    #expect(compoundRules(css, checkedSelector).isEmpty)
                    #expect(actual.items.map(\.gapBefore) == [0, 8, 8])
                    #expect(actual.items.first?.ordinaryMarker != nil)
                    #expect(actual.items.first?.taskMarker == .legacy(checked: true))
                }
            }
        }
    }
    #expect(Array(doc.document.source.utf8) == Array(source.utf8))
}

@Test func nr09bActualDonorCompoundNestedDefaultsAndQuoteRailAreLocal() throws {
    let source = "> Intro\n>\n> > Inner\n\n8. first\n   - nested\n9. second\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let index = SemanticRoleContextIndex(doc)
    let quote = try #require(doc.blocks.first)
    let parent = try #require(doc.blocks.first { if case .list = $0.content { true } else { false } })
    guard case .list(let list) = parent.content else { Issue.record("Expected list"); return }
    let first = try #require(list.items.first)
    let nested = try #require(first.blocks.first { if case .list = $0.content { true } else { false } })
    for after: Double? in [nil, 0, 6] {
        for explicit in [false, true] {
            let theme = compoundDonorTheme(profile: .markdownV2, nestedAfter: after, explicitQuote: explicit)
            let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
            for mode in [ResolvedThemeColorMode.light, .dark] {
                let mapped = try #require(CC.ResolvedThemeColorMode(rawValue: mode.rawValue))
                let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mapped,
                    adjustments: .init(textPercent: 135))
                let css = try ReaderThemeCSSProjector.project(theme, mode: mode,
                    adjustments: .init(textPercent: 135)).stylesheet
                let ul = try compoundRule(css, "main ul")
                #expect(ul.contains("padding-inline-start: 24px;"))
                #expect(compoundRules(css, "main li > ul").isEmpty == (after != nil))
                if after == nil {
                    let rule = try compoundRule(css, "main li > ul")
                    #expect(rule.contains("margin-block-end: 0px;"))
                }
                let nestedGeometry = try #require(SemanticCompoundGeometry.list(nested, context: index, selection: selection))
                #expect(nestedGeometry.indent == 24 && nestedGeometry.spacing.after == (after ?? 0))
                let quoteRules = compoundRules(css, "main blockquote")
                let rail = try #require(quoteRules.last)
                let actualMode = theme.mode(mode)
                #expect(rail.contains("border-inline-start-width: 3px;"))
                #expect(rail.contains("border-inline-start-color: " + actualMode.accent.hex + ";"))
                #expect(rail.contains("padding-inline-start: 16px;"))
                #expect(rail.contains("padding-inline-end: 0px;"))
                #expect(rail.contains("padding-block: 8px;"))
                let geometry = try #require(SemanticCompoundGeometry.quote(quote, context: index, selection: selection))
                #expect(geometry.railWidth == 3 && geometry.railColor.hex == actualMode.accent.hex)
                #expect(geometry.paddingStart == 16 && geometry.paddingEnd == 0 && geometry.paddingBlock == 8)
                #expect(geometry.spacing.before == 8 && geometry.spacing.after == 0)
                let paper = try #require(CC.ResolvedThemeColor(hex: actualMode.paper.hex))
                let accent = try #require(CC.ResolvedThemeColor(hex: actualMode.accent.hex))
                #expect(geometry.surface == (explicit ? .explicit(.linearTwoStop(paper, accent, degrees: -35)) : .paletteDefault(paper)))
            }
        }
    }
}
