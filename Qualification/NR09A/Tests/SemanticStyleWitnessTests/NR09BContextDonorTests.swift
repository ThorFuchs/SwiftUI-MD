// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias ContextRole = SemanticStyleContract.DocumentStyleRole

// Actual pinned donor types and CSS projector, independently authored
// resolved values. Not a saved Studio record or computed WebKit CSS.
private func contextDonorTheme(_ profile: ThemeRoleProfile) -> ResolvedDocumentTheme {
    func px(_ value: Double) -> ResolvedLength { .init(value: value, unit: .px)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let paper = ResolvedThemeColor(hex: mode == .light ? "#FFFFFF" : "#101010")!
        let ink = ResolvedThemeColor(hex: mode == .light ? "#111111" : "#EEEEEE")!
        let accent = ResolvedThemeColor(hex: mode == .light ? "#225577" : "#99BBDD")!
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink, size: px(17),
                text: .init(weight: .normal, slant: .normal), layout: .init(leading: leading))
            case .paragraph: return .init(role: role, font: .arial, foreground: ink, size: px(19))
            case .quote: return .init(role: role, foreground: accent, size: px(21))
            case .listItem: return .init(role: role, font: .avenirNext)
            case .taskListItem: return .init(role: role, foreground: accent)
            case .strong: return .init(role: role, font: .helveticaNeue, text: .init(weight: .bold, slant: .normal))
            case .emphasis: return .init(role: role, font: .menlo, text: .init(weight: .normal, slant: .italic))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent, layout: .init(before: px(0), after: px(8)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink, size: px(16), surface: .solid(paper))
            case .tableHeaderRow, .tableBodyRow: return .init(role: role, foreground: accent)
            case .tableHeader: return .init(role: role, text: .init(weight: .bold))
            case .tableBodyCell: return .init(role: role, foreground: ink)
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: accent, code: paper, layout: .init(leading: leading, measure: px(720), paragraphSpacing: px(16)),
            styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "90D19FE2-2D0C-4A9A-859D-ED1E0B14AD93")!,
        revision: 1, name: "NR09B donor context"), profile: profile,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
}

private func contextCSSRule(_ css: String, selector: String) throws -> String {
    try #require(css.split(separator: "\n").first { $0.hasPrefix(selector + " { ") }.map(String.init))
}

@Test func nr09bActualDonorContextDeclarationsAreConserved() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        let theme = contextDonorTheme(profile)
        let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
        for mode in [ResolvedThemeColorMode.light, .dark] {
            let css = try ReaderThemeCSSProjector.project(theme, mode: mode).stylesheet
            let targetMode = try #require(SemanticStyleContract.ResolvedThemeColorMode(rawValue: mode.rawValue))
            let selection = try SemanticStyleSelection(snapshot: snapshot, mode: targetMode)
            let strong = try contextCSSRule(css, selector: "main strong")
            let emphasis = try contextCSSRule(css, selector: "main em")
            #expect(strong.contains("font-family: 'Helvetica Neue', sans-serif;"))
            #expect(strong.contains("font-weight: 700;"))
            #expect(strong.contains("font-style: normal;"))
            #expect(emphasis.contains("font-family: 'Menlo', monospace;"))
            #expect(emphasis.contains("font-weight: 400;"))
            #expect(emphasis.contains("font-style: italic;"))
            let first = SemanticTextContextDeclarations(selection: selection, rolePath: [.body, .paragraph, .strong, .emphasis])
            let second = SemanticTextContextDeclarations(selection: selection, rolePath: [.body, .paragraph, .emphasis, .strong])
            for property: SemanticStyleContract.DocumentStyleProperty in [.font, .weight, .slant] {
                #expect(first.sourceRole(for: property) == .emphasis)
                #expect(second.sourceRole(for: property) == .strong)
            }
            let quote = try contextCSSRule(css, selector: "main blockquote > p")
            #expect(quote.contains("font-size: inherit;"))
            #expect(quote.contains("color: inherit;"))
            #expect(!quote.contains("font-family:"))
            let projectedQuote = SemanticTextContextDeclarations(selection: selection, rolePath: [.body, .quote, .paragraph])
            #expect(projectedQuote.sourceRole(for: .size) == .quote)
            #expect(projectedQuote.sourceRole(for: .foreground) == .quote)
            #expect(projectedQuote.sourceRole(for: .font) == .paragraph)
            if profile == .markdownV2 {
                let row = try contextCSSRule(css, selector: "main table > tbody > tr")
                let cell = try contextCSSRule(css, selector: "main table > tbody > tr > td")
                #expect(row.contains("color: " + theme.mode(mode).accent.hex + ";"))
                #expect(cell.contains("color: " + theme.mode(mode).ink.hex + ";"))
                let projectedCell = SemanticTextContextDeclarations(selection: selection,
                    rolePath: [.body, .table, .tableBodyRow, .tableBodyCell])
                #expect(projectedCell.sourceRole(for: .foreground) == .tableBodyCell)
            }
        }
    }
}

@Test func nr09bActualDonorTaskNilOverrideDifferenceIsExplicit() throws {
    let theme = contextDonorTheme(.markdownV2)
    let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
    let selection = try SemanticStyleSelection(snapshot: snapshot, mode: .light)
    let css = try ReaderThemeCSSProjector.project(theme, mode: .light).stylesheet
    let list = try contextCSSRule(css, selector: "main li")
    #expect(list.contains("font-family: 'Avenir Next', sans-serif;"))
    let selector = #"main li:is(.task-list-item, [data-task], :has(> input[type="checkbox"][disabled], > p > input[type="checkbox"][disabled]))"#
    let task = try contextCSSRule(css, selector: selector)
    // NR09B-C01: actual CSS explicitly resets the same-element font
    // declaration to inherit. This is not a claim of computed CSS parity.
    #expect(task.contains("font-family: inherit;"))
    #expect(!task.contains("'Avenir Next'"))
    let context: [ContextRole] = [.body, .unorderedList, .taskListItem, .paragraph]
    let native = SemanticTextContextDeclarations(selection: selection, rolePath: context)
    #expect(native.sourceRole(for: .font) == .listItem)
    #expect(native.sourceRole(for: .foreground) == .taskListItem)
}
