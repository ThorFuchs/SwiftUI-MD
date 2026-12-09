// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias Paint = SemanticStyleContract

// Independently authored resolved values passed through the exact
// canonical donor encoder and projector, not a saved Studio record.
// CSS emission is a declaration witness, not a measured WebKit result.
private func paintDonorTheme(_ profile: ThemeRoleProfile,
    explicitQuote: Bool = false) -> ResolvedDocumentTheme {
    func color(_ hex: String) -> ResolvedThemeColor { ResolvedThemeColor(hex: hex)! }
    func px(_ n: Double) -> ResolvedLength { .init(value: n, unit: .px)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let dark = mode == .dark
        let paper = color(dark ? "#101010" : "#FFFFFF")
        let ink = color(dark ? "#EEEEEE" : "#111111")
        let bodyInk = color(dark ? "#D0D0D0" : "#202020")
        let accent = color(dark ? "#99BBDD" : "#225577")
        let code = color(dark ? "#303030" : "#EEEEEE")
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: bodyInk,
                size: px(17), layout: .init(leading: leading))
            case .paragraph: return .init(role: role, foreground: color("#333333"))
            case .strong: return .init(role: role, foreground: color("#AA2200"), text: .init(weight: .bold))
            case .emphasis: return .init(role: role, foreground: color("#005599"), text: .init(slant: .italic))
            case .quote: return .init(role: role, foreground: accent,
                surface: explicitQuote ? .solid(paper) : nil)
            case .link: return .init(role: role, foreground: accent)
            case .listItem: return .init(role: role, foreground: color("#336644"))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15),
                surface: .solid(color("#DDCCAA")))
            case .thematicBreak: return .init(role: role, foreground: accent,
                layout: .init(before: px(0), after: px(8)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink,
                size: px(16), surface: .solid(paper))
            case .table: return .init(role: role, surface: .solid(code))
            case .tableHeaderRow: return .init(role: role, foreground: accent)
            case .tableBodyRow: return .init(role: role, foreground: accent,
                surface: .linearTwoStop(paper, accent, degrees: -35))
            case .tableBodyCell: return .init(role: role, foreground: ink)
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: accent, code: code, layout: .init(leading: leading,
                measure: px(720), paragraphSpacing: px(16)), styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "D7F431B8-D379-4470-A3D1-2C13BE715384")!,
        revision: 1, name: "NR09B.4 donor paint"), profile: profile,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
}

private func paintCSSRule(_ css: String, _ selector: String) throws -> String {
    try #require(css.split(separator: "\n").first { $0.hasPrefix(selector + " { ") }.map(String.init))
}

@Test func nr09bActualDonorPaintConservesBodyInkLocalDefaultsAndOrderedColors() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        for explicit in [false, true] {
            let theme = paintDonorTheme(profile, explicitQuote: explicit)
            let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
            for mode in [ResolvedThemeColorMode.light, .dark] {
                let actual = theme.mode(mode)
                let mappedMode = try #require(Paint.ResolvedThemeColorMode(rawValue: mode.rawValue))
                let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode,
                    adjustments: .init(textPercent: 135))
                let css = try ReaderThemeCSSProjector.project(theme, mode: mode,
                    adjustments: .init(textPercent: 135)).stylesheet
                let root = try paintCSSRule(css, ":root")
                let quote = try paintCSSRule(css, "main blockquote")
                let pre = try paintCSSRule(css, "main pre")
                let preCode = try paintCSSRule(css, "main pre code")
                let parent = try paintCSSRule(css, "main blockquote > p")
                let strong = try paintCSSRule(css, "main strong")
                let emphasis = try paintCSSRule(css, "main em")
                let bodyColor = try #require(actual.style(for: .body)?.foreground)
                #expect(bodyColor != actual.ink)
                #expect(root.contains("color: " + bodyColor.hex + ";"))
                #expect(root.contains("background-color: " + actual.paper.hex + ";"))
                #expect(quote.contains("background: " + actual.paper.hex + ";"))
                #expect(pre.contains("background: " + actual.code.hex + ";"))
                #expect(preCode.contains("background: transparent;"))
                #expect(preCode.contains("color: inherit;"))
                #expect(parent.contains("color: inherit;"))
                #expect(strong.contains("color: #AA2200;"))
                #expect(emphasis.contains("color: #005599;"))

                let body = try #require(SemanticPaintProjection.foreground(selection: selection, rolePath: [.body]))
                #expect(body.sourceRole == .body && body.color.hex == bodyColor.hex)
                let a = try #require(SemanticPaintProjection.foreground(selection: selection,
                    rolePath: [.body, .paragraph, .strong, .emphasis]))
                let b = try #require(SemanticPaintProjection.foreground(selection: selection,
                    rolePath: [.body, .paragraph, .emphasis, .strong]))
                #expect(a.sourceRole == .emphasis && a.color.hex == "#005599")
                #expect(b.sourceRole == .strong && b.color.hex == "#AA2200")
                let inherited = try #require(SemanticPaintProjection.foreground(selection: selection,
                    rolePath: [.body, .quote, .paragraph]))
                #expect(inherited.sourceRole == .quote && inherited.color.hex == actual.accent.hex)

                let paper = try #require(Paint.ResolvedThemeColor(hex: actual.paper.hex))
                let code = try #require(Paint.ResolvedThemeColor(hex: actual.code.hex))
                #expect(SemanticPaintProjection.surface(selection: selection, role: .paper) == .documentPaper(paper))
                #expect(SemanticPaintProjection.surface(selection: selection, role: .quote) ==
                    (explicit ? .explicit(.solid(paper)) : .paletteDefault(paper)))
                #expect(SemanticPaintProjection.surface(selection: selection, role: .code) == .paletteDefault(code))
                #expect(SemanticPaintProjection.surface(selection: selection, role: .tableHeader) == .transparent)
            }
        }
    }
}

@Test func nr09bActualDonorPaintPreservesGradientStopsAndOddRowLocality() throws {
    let theme = paintDonorTheme(.markdownV2)
    let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
    for mode in [ResolvedThemeColorMode.light, .dark] {
        let actual = theme.mode(mode)
        let mappedMode = try #require(Paint.ResolvedThemeColorMode(rawValue: mode.rawValue))
        let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode)
        let css = try ReaderThemeCSSProjector.project(theme, mode: mode).stylesheet
        let row = try paintCSSRule(css, "main table > tbody > tr")
        let odd = try paintCSSRule(css, "main table > tbody > tr:nth-child(odd)")
        let cell = try paintCSSRule(css, "main table > tbody > tr > td")
        let header = try paintCSSRule(css, "main table > thead > tr")
        let code = try paintCSSRule(css, "main code:not(pre code)")
        #expect(row.contains("background: transparent;"))
        #expect(odd.contains("background: linear-gradient(55deg, " + actual.paper.hex +
            " 0%, " + actual.accent.hex + " 100%);"))
        #expect(cell.contains("background: transparent;"))
        #expect(header.contains("background: transparent;"))
        #expect(code.contains("background: #DDCCAA;"))
        let paper = try #require(Paint.ResolvedThemeColor(hex: actual.paper.hex))
        let accent = try #require(Paint.ResolvedThemeColor(hex: actual.accent.hex))
        #expect(SemanticPaintProjection.surface(selection: selection, role: .tableBodyRow) ==
            .explicit(.linearTwoStop(paper, accent, degrees: -35)))
        #expect(SemanticPaintProjection.surface(selection: selection, role: .tableBodyCell) == .transparent)
        #expect(SemanticPaintProjection.surface(selection: selection, role: .tableHeaderRow) == .transparent)
        let rowForeground = try #require(SemanticPaintProjection.foreground(selection: selection,
            rolePath: [.body, .table, .tableBodyRow]))
        let cellForeground = try #require(SemanticPaintProjection.foreground(selection: selection,
            rolePath: [.body, .table, .tableBodyRow, .tableBodyCell]))
        #expect(rowForeground.sourceRole == .tableBodyRow && rowForeground.color.hex == actual.accent.hex)
        #expect(cellForeground.sourceRole == .tableBodyCell && cellForeground.color.hex == actual.ink.hex)
    }
}


@Test func nr09bActualDonorDecorationDeclarationsConserveExplicitNoneAndStructuralStrike() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        let base = paintDonorTheme(profile)
        func decorated(_ mode: ResolvedThemeMode) -> ResolvedThemeMode {
            let styles = mode.styles.map { style -> ResolvedSemanticStyle in
                var text = style.text
                switch style.role {
                case .strong: text.decoration = .some(.none)
                case .emphasis: text.decoration = .underline
                default: break
                }
                return .init(role: style.role, font: style.font, foreground: style.foreground,
                    size: style.size, surface: style.surface, text: text, layout: style.layout, marker: style.marker)
            }
            return .init(mode: mode.mode, paper: mode.paper, ink: mode.ink, accent: mode.accent,
                muted: mode.muted, rule: mode.rule, code: mode.code, layout: mode.layout, styles: styles)
        }
        let theme = ResolvedDocumentTheme(identity: base.identity, profile: profile,
            light: decorated(base.light), dark: decorated(base.dark), diagnostics: base.diagnostics)
        let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
        for mode in [ResolvedThemeColorMode.light, .dark] {
            let css = try ReaderThemeCSSProjector.project(theme, mode: mode).stylesheet
            let strong = try paintCSSRule(css, "main strong")
            let emphasis = try paintCSSRule(css, "main em")
            let link = try paintCSSRule(css, "main a")
            #expect(strong.contains("text-decoration-line: none;"))
            #expect(emphasis.contains("text-decoration-line: underline;"))
            #expect(!link.contains("text-decoration-line:"))
            if profile == .markdownV2 {
                let strike = try paintCSSRule(css, "main :is(del, s)")
                #expect(strike.contains("text-decoration-line: line-through;"))
            }
            let mappedMode = try #require(Paint.ResolvedThemeColorMode(rawValue: mode.rawValue))
            let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode)
            let nested = try #require(SemanticDecorationProjection.resolve(selection: selection,
                rolePath: [.body, .paragraph, .emphasis, .strong, .emphasis, .strikethrough]))
            let bareLink = try #require(SemanticDecorationProjection.resolve(selection: selection,
                rolePath: [.body, .paragraph, .link]))
            #expect(nested.underlineSources == [.emphasis, .emphasis] && nested.strike)
            #expect(bareLink.underlineSources.isEmpty && !bareLink.strike)
            // CSS emission, not computed WebKit decoration propagation:
            // nil link uses no implicit native UA or contrast preference.
        }
    }
}
