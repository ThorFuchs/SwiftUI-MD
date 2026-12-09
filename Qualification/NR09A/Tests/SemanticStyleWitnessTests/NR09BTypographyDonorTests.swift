// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

// Independent resolved-value fixture through the actual pinned donor
// Encodable model and CSS projector. Emitted declarations are evidence;
// computed WebKit values and installed native faces are not tested here.
private func typographyDonorTheme(_ profile: ThemeRoleProfile) -> ResolvedDocumentTheme {
    func px(_ v: Double) -> ResolvedLength { .init(value: v, unit: .px)! }
    func rem(_ v: Double) -> ResolvedLength { .init(value: v, unit: .rem)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let paper = ResolvedThemeColor(hex: mode == .light ? "#FFFFFF" : "#101010")!
        let ink = ResolvedThemeColor(hex: mode == .light ? "#111111" : "#EEEEEE")!
        let accent = ResolvedThemeColor(hex: "#4488AA")!
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink,
                size: px(20), layout: .init(leading: leading))
            case .h1: return .init(role: role, size: rem(2), text: .init(weight: .semibold))
            case .paragraph: return .init(role: role, size: rem(1.25))
            case .quote: return .init(role: role, size: rem(1.5), text: .init(weight: .bolder))
            case .strong: return .init(role: role, text: .init(weight: .bolder, slant: .normal))
            case .emphasis: return .init(role: role, text: .init(weight: .bolder, slant: .italic))
            case .link: return .init(role: role, text: .init(weight: .normal, slant: .normal))
            case .listItem, .taskListItem: return .init(role: role, text: .init(weight: .bolder))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: rem(0.875), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent, layout: .init(before: px(0), after: px(8)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink, size: px(16), surface: .solid(paper))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink, rule: accent,
            code: paper, layout: .init(leading: leading, measure: px(720), paragraphSpacing: px(16)),
            styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "23C79055-D40A-478B-B178-888FE82D4388")!,
        revision: 1, name: "NR09B.3a donor typography"), profile: profile,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
}

private func typographyCSSRule(_ css: String, _ selector: String) throws -> String {
    try #require(css.split(separator: "\n").first { $0.hasPrefix(selector + " { ") }.map(String.init))
}

@Test func nr09bActualDonorTypographyEmitsCanonicalBaselineScaleAndRelativeDeclarations() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        let theme = typographyDonorTheme(profile)
        let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
        for mode in [ResolvedThemeColorMode.light, .dark] {
            let css = try ReaderThemeCSSProjector.project(theme, mode: mode,
                adjustments: .init(textPercent: 125)).stylesheet
            let mappedMode = try #require(SemanticStyleContract.ResolvedThemeColorMode(rawValue: mode.rawValue))
            let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode,
                adjustments: .init(textPercent: 125))
            let root = try typographyCSSRule(css, ":root")
            let body = try typographyCSSRule(css, "main")
            let heading = try typographyCSSRule(css, "main h1")
            let strong = try typographyCSSRule(css, "main strong")
            let emphasis = try typographyCSSRule(css, "main em")
            let quote = try typographyCSSRule(css, "main blockquote > p")
            let header = try typographyCSSRule(css, "main th")
            #expect(root.contains("font-size: 16px;"))
            #expect(body.contains("font-size: 25px;"))
            #expect(body.contains("font-weight: 400;"))
            #expect(body.contains("font-style: normal;"))
            #expect(heading.contains("font-size: 2.5rem;"))
            #expect(heading.contains("font-weight: 600;"))
            #expect(strong.contains("font-weight: bolder;"))
            #expect(emphasis.contains("font-weight: bolder;"))
            #expect(quote.contains("font-weight: inherit;"))
            #expect(header.contains("font-weight: 700;"))
            func logical(_ path: [SemanticStyleContract.DocumentStyleRole]) throws -> SemanticTypographyValue {
                try #require(SemanticTypographyProjection.resolve(selection: selection, rolePath: path))
            }
            let computedBody = try logical([.body])
            let computedHeading = try logical([.body, .h1])
            let nested = try logical([.body, .paragraph, .strong, .emphasis])
            let inherited = try logical([.body, .quote, .paragraph])
            let cell = try logical([.body, .table, .tableHeaderRow, .tableHeader])
            #expect(computedBody.logicalFontPixels == 25 && computedBody.weight == 400)
            #expect(computedHeading.logicalFontPixels == 40 && computedHeading.weight == 600)
            #expect(nested.weight == 900 && nested.slant == .italic)
            #expect(inherited.logicalFontPixels == 30 && inherited.weight == 700)
            #expect(cell.weight == 700)
            // Both listItem and taskListItem are bolder; the same-element
            // overlay must compute it once, not as two nested ancestors.
            let task = try logical([.body, .unorderedList, .taskListItem, .paragraph])
            #expect(task.weight == 700)
            if profile == .markdownV2 {
                let code = try typographyCSSRule(css, "main code:not(pre code)")
                #expect(code.contains("font-size: 1.09375rem;"))
                let computed = try logical([.body, .paragraph, .inlineCode])
                #expect(computed.logicalFontPixels == 17.5 && computed.font == .menlo)
            }
        }
    }
}
