// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias Geometry = SemanticStyleContract

// Independently authored resolved donor fixture. The transferred snapshot
// and actual CSS emission are evidence, not measured WebKit layout.
private func geometryDonorTheme(_ profile: ThemeRoleProfile,
    parentLeading: Bool = true, taskLeading: Bool = false) -> ResolvedDocumentTheme {
    func px(_ n: Double) -> ResolvedLength { .init(value: n, unit: .px)! }
    func rem(_ n: Double) -> ResolvedLength { .init(value: n, unit: .rem)! }
    func ratio(_ n: Double) -> ResolvedLeading { .init(ratio: n)! }
    func resolved(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let dark = mode == .dark
        let paper = ResolvedThemeColor(hex: dark ? "#101010" : "#FFFFFF")!
        let ink = ResolvedThemeColor(hex: dark ? "#EEEEEE" : "#111111")!
        let accent = ResolvedThemeColor(hex: "#447799")!
        let baseLeading = ratio(dark ? 1.8 : 1.5)
        let spacing = dark ? px(24) : rem(1.25)
        let styles: [ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink,
                size: px(20), layout: .init(leading: baseLeading))
            case .h1: return .init(role: role, layout: .init(leading: ratio(1.25), after: px(0)))
            case .h3: return .init(role: role, layout: .init(before: rem(2), after: rem(0.5)))
            case .paragraph: return .init(role: role, layout: .init(leading: ratio(1.35),
                firstLineIndent: rem(0.75), before: px(3)))
            case .quote: return .init(role: role, layout: .init(
                leading: parentLeading ? ratio(1.65) : nil, before: rem(0.5)))
            case .listItem: return .init(role: role, layout: .init(
                leading: parentLeading ? ratio(1.55) : nil))
            case .taskListItem: return .init(role: role, layout: .init(
                leading: taskLeading ? ratio(1.85) : nil))
            case .orderedList: return .init(role: role, layout: .init(before: rem(0.25), after: px(0)))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent,
                layout: .init(before: rem(0.25), after: px(6)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink,
                size: px(16), surface: .solid(paper))
            case .table: return .init(role: role, layout: .init(before: px(2), measure: rem(30)))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: accent, code: paper, layout: .init(leading: baseLeading,
                measure: dark ? px(640) : rem(45), paragraphSpacing: spacing), styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "4D701B71-A730-446C-AB3E-B43C3E916209")!,
        revision: 1, name: "NR09B.5a geometry donor witness"), profile: profile,
        light: resolved(.light), dark: resolved(.dark), diagnostics: [])
}

private func geometryRules(_ css: String, _ selector: String) -> [String] {
    css.split(separator: "\n").filter { $0.hasPrefix(selector + " { ") }.map(String.init)
}

private func geometryRule(_ css: String, _ selector: String) throws -> String {
    try #require(geometryRules(css, selector).first)
}

@Test func nr09bActualDonorGeometryConservesReadingAdjustmentsAndLocalSpacing() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        let theme = geometryDonorTheme(profile)
        let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
        for mode in [ResolvedThemeColorMode.light, .dark] {
            let mappedMode = try #require(Geometry.ResolvedThemeColorMode(rawValue: mode.rawValue))
            let fixed = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode)
            let baseline = try #require(SemanticGeometryProjection.reading(selection: fixed))
            let spacing = mode == .light ? 20.0 : 24.0
            let cssSpacing = mode == .light ? "1.25rem" : "24px"
            #expect(baseline.measure == .logicalPixels(mode == .light ? 720 : 640))
            #expect(baseline.paragraphSpacing == spacing)
            let widths: [(ReaderThemeAdjustments.Width, String, SemanticReadingMeasure)] = [
                (.themeDefault, mode == .light ? "45rem" : "640px", baseline.measure),
                (.narrow, "52ch", .zeroAdvanceUnits(52)),
                (.standard, "68ch", .zeroAdvanceUnits(68)),
                (.wide, "84ch", .zeroAdvanceUnits(84))
            ]
            let leadings: [(ReaderThemeAdjustments.Leading, Double, String)] = [
                (.themeDefault, mode == .light ? 1.5 : 1.8, mode == .light ? "1.5" : "1.8"),
                (.tight, 1.45, "1.45"), (.normal, 1.70, "1.7"), (.relaxed, 1.95, "1.95")
            ]
            for percent in [85, 100, 135] {
                for (width, cssWidth, expectedMeasure) in widths {
                    for (leading, expectedLeading, cssLeading) in leadings {
                        let actual = try ReaderThemeCSSProjector.project(theme, mode: mode,
                            adjustments: .init(textPercent: percent, leading: leading, width: width))
                        let targetLeading = try #require(Geometry.ReaderThemeAdjustments.Leading(rawValue: leading.rawValue))
                        let targetWidth = try #require(Geometry.ReaderThemeAdjustments.Width(rawValue: width.rawValue))
                        let selected = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode,
                            adjustments: .init(textPercent: percent, leading: targetLeading, width: targetWidth))
                        let projected = try #require(SemanticGeometryProjection.reading(selection: selected))
                        let body = try geometryRule(actual.stylesheet, "main")
                        #expect(body.contains("max-width: " + cssWidth + ";"))
                        #expect(body.contains("line-height: " + cssLeading + ";"))
                        #expect(projected.measure == expectedMeasure)
                        #expect(projected.leading == expectedLeading)
                        #expect(projected.paragraphSpacing == spacing)

                        let para = try geometryRule(actual.stylesheet, "main p")
                        #expect(para.contains("margin-block-start: 3px;"))
                        #expect(para.contains("margin-block-end: " + cssSpacing + ";"))
                        #expect(para.contains("line-height: " + (leading == .themeDefault ? "1.35" : cssLeading) + ";"))
                        let h1 = try geometryRule(actual.stylesheet, "main h1")
                        let h2 = try geometryRule(actual.stylesheet, "main h2")
                        let h3 = try geometryRule(actual.stylesheet, "main h3")
                        #expect(h1.contains("line-height: 1.25;"))
                        #expect(h1.contains("margin-block-end: 0px;"))
                        #expect(h2.contains("line-height: 1.2;"))
                        #expect(h2.contains("margin-block-start: 32px;"))
                        #expect(h2.contains("margin-block-end: 9.6px;"))
                        #expect(h3.contains("margin-block-start: 2rem;"))
                        #expect(h3.contains("margin-block-end: 0.5rem;"))
                        let ordered = try geometryRule(actual.stylesheet, "main ol")
                        let unordered = try geometryRule(actual.stylesheet, "main ul")
                        #expect(ordered.contains("margin-block-start: 0.25rem;"))
                        #expect(ordered.contains("margin-block-end: 0px;"))
                        #expect(unordered.contains("margin-block-start: 0px;"))
                        #expect(unordered.contains("margin-block-end: " + cssSpacing + ";"))
                        // pre receives a second final rule, not inherited margins.
                        let pre = try #require(geometryRules(actual.stylesheet, "main pre").last)
                        #expect(pre.contains("margin-block-start: 0px;"))
                        #expect(pre.contains("margin-block-end: " + cssSpacing + ";"))
                        let expected: [(Geometry.DocumentStyleRole, Double, Double)] = [
                            (.paragraph, 3, spacing), (.quote, 8, spacing),
                            (.h1, 0, 0), (.h2, 32, 9.6), (.h3, 32, 8),
                            (.orderedList, 4, 0), (.unorderedList, 0, spacing), (.code, 0, spacing)
                        ]
                        for (role, before, after) in expected {
                            let local = try #require(SemanticGeometryProjection.blockSpacing(selection: selected, role: role))
                            #expect(local.before == before && local.after == after)
                        }
                        if profile == .markdownV2 {
                            let table = try geometryRule(actual.stylesheet, "main table")
                            let hr = try geometryRule(actual.stylesheet, "main hr")
                            #expect(table.contains("margin-block-start: 2px;"))
                            #expect(table.contains("margin-block-end: " + cssSpacing + ";"))
                            #expect(hr.contains("margin-block-start: 0.25rem;"))
                            #expect(hr.contains("margin-block-end: 6px;"))
                            let t = try #require(SemanticGeometryProjection.blockSpacing(selection: selected, role: .table))
                            let r = try #require(SemanticGeometryProjection.blockSpacing(selection: selected, role: .thematicBreak))
                            #expect(t.before == 2 && t.after == spacing)
                            #expect(r.before == 4 && r.after == 6)
                        } else {
                            #expect(SemanticGeometryProjection.blockSpacing(selection: selected, role: .table) == nil)
                            #expect(SemanticGeometryProjection.blockSpacing(selection: selected, role: .thematicBreak) == nil)
                        }
                    }
                }
            }
        }
    }
}

@Test func nr09bActualDonorGeometryParentLeadingIsConditionalAndHeadingLocal() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        for parents in [false, true] {
            for explicitTask in [false, true] {
                let theme = geometryDonorTheme(profile, parentLeading: parents, taskLeading: explicitTask)
                let snapshot = try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(theme))
                for mode in [ResolvedThemeColorMode.light, .dark] {
                    let mappedMode = try #require(Geometry.ResolvedThemeColorMode(rawValue: mode.rawValue))
                    let selected = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode)
                    let css = try ReaderThemeCSSProjector.project(theme, mode: mode).stylesheet
                    let quoteOverride = geometryRules(css, "main blockquote > p")
                    let listOverride = geometryRules(css, "main li > p")
                    #expect(quoteOverride.contains { $0.contains("line-height: inherit;") } == parents)
                    #expect(listOverride.contains { $0.contains("line-height: inherit;") } == parents)
                    let quote = try #require(SemanticGeometryProjection.leading(selection: selected,
                        rolePath: [.body, .quote, .paragraph]))
                    let list = try #require(SemanticGeometryProjection.leading(selection: selected,
                        rolePath: [.body, .quote, .unorderedList, .listItem, .paragraph]))
                    #expect(quote.ratio == (parents ? 1.65 : 1.35))
                    #expect(quote.source == .role(parents ? .quote : .paragraph))
                    #expect(list.ratio == (parents ? 1.55 : 1.35))
                    #expect(list.source == .role(parents ? .listItem : .paragraph))
                    let task = try #require(SemanticGeometryProjection.leading(selection: selected,
                        rolePath: [.body, .unorderedList, .taskListItem, .paragraph]))
                    let activeTask = profile == .markdownV2 && explicitTask
                    #expect(task.ratio == (activeTask ? 1.85 : parents ? 1.55 : 1.35))
                    #expect(task.source == .role(activeTask ? .taskListItem : parents ? .listItem : .paragraph))
                    // Native task overlay is a declared policy; do not
                    // infer actual WebKit task selector/computed parity.
                    let heading = try #require(SemanticGeometryProjection.leading(selection: selected,
                        rolePath: [.body, .quote, .h2, .strong]))
                    #expect(heading.ratio == 1.2 && heading.source == .headingBaseline(.h2))
                    let adjusted = try SemanticStyleSelection(snapshot: snapshot, mode: mappedMode,
                        adjustments: .init(leading: .relaxed))
                    let adjustedCSS = try ReaderThemeCSSProjector.project(theme, mode: mode,
                        adjustments: .init(leading: .relaxed)).stylesheet
                    let parentRule = try geometryRule(adjustedCSS, "main blockquote > p")
                    let liRule = try geometryRule(adjustedCSS, "main li > p")
                    #expect(parentRule.contains("line-height: inherit;"))
                    #expect(liRule.contains("line-height: inherit;"))
                    let para = try #require(SemanticGeometryProjection.leading(selection: adjusted,
                        rolePath: [.body, .quote, .paragraph, .emphasis]))
                    let adjustedHeading = try #require(SemanticGeometryProjection.leading(selection: adjusted,
                        rolePath: [.body, .quote, .h2, .strong]))
                    #expect(para.ratio == 1.95 && para.source == .windowAdjustment)
                    #expect(adjustedHeading == heading)
                }
            }
        }
    }
}
