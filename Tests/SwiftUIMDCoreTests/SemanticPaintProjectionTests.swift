// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUIMDCore
import Testing

private typealias PaintContract = SemanticStyleContract
private typealias PaintRole = PaintContract.DocumentStyleRole
private typealias PaintColor = PaintContract.ResolvedThemeColor

private func paintColor(_ hex: String) -> PaintColor { PaintColor(hex: hex)! }

// Independently authored admitted values, not an actual saved Studio record.
private func paintSelection(profile: PaintContract.ThemeRoleProfile = .markdownV2,
    mode: PaintContract.ResolvedThemeColorMode = .light,
    percent: Int = 100, explicitQuote: Bool = false) throws -> SemanticStyleSelection {
    func px(_ value: Double) -> PaintContract.ResolvedLength { .init(value: value, unit: .px)! }
    let leading = PaintContract.ResolvedLeading(ratio: 1.5)!
    func resolved(_ mode: PaintContract.ResolvedThemeColorMode) -> PaintContract.ResolvedThemeMode {
        let dark = mode == .dark
        let paper = paintColor(dark ? "#101010" : "#FFFFFF")
        let ink = paintColor(dark ? "#EEEEEE" : "#111111")
        let accent = paintColor(dark ? "#99BBDD" : "#225577")
        let code = paintColor(dark ? "#303030" : "#EEEEEE")
        let styles: [PaintContract.ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink, size: px(17),
                layout: .init(leading: leading))
            case .paragraph: return .init(role: role, foreground: paintColor(dark ? "#DDDDDD" : "#333333"))
            case .strong: return .init(role: role, foreground: paintColor("#AA2200"), text: .init(weight: .bold))
            case .emphasis: return .init(role: role, foreground: paintColor("#005599"), text: .init(slant: .italic))
            case .link: return .init(role: role, foreground: accent)
            case .quote: return .init(role: role, foreground: accent,
                surface: explicitQuote ? .solid(code) : nil)
            case .listItem: return .init(role: role, foreground: paintColor("#336644"))
            case .taskListItem: return .init(role: role)
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .inlineCode: return .init(role: role, font: .menlo, size: px(15),
                surface: .solid(paintColor("#DDCCAA")))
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
            rule: accent, code: code, layout: .init(leading: leading, measure: px(720),
                paragraphSpacing: px(16)), styles: styles)
    }
    let theme = PaintContract.ResolvedDocumentTheme(
        identity: .init(id: UUID(uuidString: "87433D4B-1D06-4850-8B8A-06C70A0C48C1")!,
            revision: 1, name: "NR09B.4a paint witness"),
        profile: profile, light: resolved(.light), dark: resolved(.dark), diagnostics: [])
    return try SemanticStyleSelection(snapshot: .init(encodedTheme: JSONEncoder().encode(theme)),
        mode: mode, adjustments: .init(textPercent: percent))
}

private func foreground(_ selection: SemanticStyleSelection, _ path: [PaintRole])
    throws -> SemanticForegroundValue {
    try #require(SemanticPaintProjection.foreground(selection: selection, rolePath: path))
}

@Test func nr09bPaintForegroundHonorsOrderedInlineDeclarations() throws {
    let selection = try paintSelection()
    let a = try foreground(selection, [.body, .paragraph, .strong, .emphasis])
    let b = try foreground(selection, [.body, .paragraph, .emphasis, .strong])
    let inherited = try foreground(selection, [.body, .paragraph, .inlineCode])
    #expect(a.color.hex == "#005599" && a.sourceRole == .emphasis)
    #expect(b.color.hex == "#AA2200" && b.sourceRole == .strong)
    #expect(inherited.color.hex == "#333333" && inherited.sourceRole == .paragraph)
    #expect(a != b)
}

@Test func nr09bPaintForegroundConservesImmediateParentAndTablePrecedence() throws {
    let selection = try paintSelection()
    let quote = try foreground(selection, [.body, .quote, .paragraph])
    let nested = try foreground(selection, [.body, .quote, .unorderedList, .listItem, .paragraph, .link])
    let task = try foreground(selection, [.body, .unorderedList, .taskListItem, .paragraph])
    let header = try foreground(selection, [.body, .table, .tableHeaderRow, .tableHeader])
    let cell = try foreground(selection, [.body, .table, .tableBodyRow, .tableBodyCell])
    #expect(quote.sourceRole == .quote && quote.color.hex == "#225577")
    #expect(nested.sourceRole == .link && nested.color.hex == "#225577")
    // Retain approved native same-element task overlay (NR09B-C01).
    #expect(task.sourceRole == .listItem && task.color.hex == "#336644")
    #expect(header.sourceRole == .tableHeaderRow && header.color.hex == "#225577")
    #expect(cell.sourceRole == .tableBodyCell && cell.color.hex == "#111111")
}

@Test func nr09bPaintModeAndTypographyScaleDoNotChangeSurfaceSemantics() throws {
    let light = try paintSelection()
    let dark = try paintSelection(mode: .dark)
    let scaled = try paintSelection(percent: 135)
    let a = try foreground(light, [.body])
    let b = try foreground(dark, [.body])
    let c = try foreground(scaled, [.body])
    #expect(a.color.hex == "#111111" && b.color.hex == "#EEEEEE")
    #expect(a == c)
    #expect(SemanticPaintProjection.surface(selection: light, role: .paper) == .documentPaper(paintColor("#FFFFFF")))
    #expect(SemanticPaintProjection.surface(selection: dark, role: .paper) == .documentPaper(paintColor("#101010")))
    for role in PaintRole.allCases {
        #expect(SemanticPaintProjection.surface(selection: light, role: role) ==
                SemanticPaintProjection.surface(selection: scaled, role: role))
    }
}

@Test func nr09bPaintSurfacesAreLocalAndPreserveExplicitVersusPaletteDefaults() throws {
    let selection = try paintSelection()
    let explicit = try paintSelection(explicitQuote: true)
    #expect(SemanticPaintProjection.surface(selection: selection, role: .quote) == .paletteDefault(paintColor("#FFFFFF")))
    #expect(SemanticPaintProjection.surface(selection: selection, role: .code) == .paletteDefault(paintColor("#EEEEEE")))
    #expect(SemanticPaintProjection.surface(selection: explicit, role: .quote) == .explicit(.solid(paintColor("#EEEEEE"))))
    #expect(SemanticPaintProjection.surface(selection: selection, role: .table) == .explicit(.solid(paintColor("#EEEEEE"))))
    #expect(SemanticPaintProjection.surface(selection: selection, role: .tableBodyRow) ==
        .explicit(.linearTwoStop(paintColor("#FFFFFF"), paintColor("#225577"), degrees: -35)))
    #expect(SemanticPaintProjection.surface(selection: selection, role: .tableBodyCell) == .transparent)
    #expect(SemanticPaintProjection.surface(selection: selection, role: .tableHeader) == .transparent)
    #expect(SemanticPaintProjection.surface(selection: selection, role: .paragraph) == .notApplicable)
    #expect(SemanticPaintProjection.surface(selection: selection, role: .inlineCode) == .explicit(.solid(paintColor("#DDCCAA"))))
}

@Test func nr09bPaintProfileAndPathGuardsDoNotGrantReservedRoles() throws {
    let v1 = try paintSelection(profile: .markdownV1)
    let v2 = try paintSelection()
    #expect(SemanticPaintProjection.surface(selection: v1, role: .inlineCode) == .outsideProfile)
    #expect(SemanticPaintProjection.surface(selection: v1, role: .image) == .outsideProfile)
    #expect(SemanticPaintProjection.surface(selection: v2, role: .image) == .reserved)
    #expect(SemanticPaintProjection.surface(selection: v2, role: .displayMath) == .outsideProfile)
    #expect(SemanticPaintProjection.surface(selection: v2, role: .strong) == .notApplicable)
    let reserved = try foreground(v2, [.body, .paragraph, .image])
    #expect(reserved.sourceRole == .paragraph && reserved.color.hex == "#333333")
    let headerV1 = try foreground(v1, [.body, .table, .tableHeaderRow, .tableHeader])
    #expect(headerV1.sourceRole == .body)
    #expect(SemanticPaintProjection.foreground(selection: v2, rolePath: []) == nil)
    #expect(SemanticPaintProjection.foreground(selection: v2, rolePath: [.paragraph]) == nil)
    #expect(SemanticPaintProjection.foreground(selection: v2, rolePath: [.body, .paper]) == nil)
    #expect(SemanticPaintProjection.foreground(selection: v2, rolePath: [.body, .body]) == nil)
}
