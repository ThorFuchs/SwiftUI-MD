// SPDX-License-Identifier: Apache-2.0
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias C = SemanticStyleContract
private typealias Donor = CanonicalThemeWitness.ResolvedDocumentTheme

// Authored resolved-value fixture, not a claimed export of a saved Studio
// record. The encoder and CSS projector below are the exact donor sources.
private func fixture(_ profile: ThemeRoleProfile = .markdownV2, revision: Int = 1,
                     paragraphColor: String? = nil) throws -> Donor {
    func px(_ value: Double) -> ResolvedLength { .init(value: value, unit: .px)! }
    let leading = ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: ResolvedThemeColorMode) throws -> ResolvedThemeMode {
        let dark = mode == .dark
        let paper = try #require(ResolvedThemeColor(hex: dark ? "#111827" : "#FFFFFF"))
        let ink = try #require(ResolvedThemeColor(hex: dark ? "#F2F5F7" : "#18232C"))
        let accent = try #require(ResolvedThemeColor(hex: dark ? "#80C8E0" : "#135779"))
        let reading = ResolvedReadingLayout(leading: leading, measure: px(720), paragraphSpacing: px(16))
        let styles: [ResolvedSemanticStyle] = try profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body:
                return .init(role: role, font: .georgia, foreground: ink, size: px(17),
                    text: .init(weight: .normal, slant: .normal), layout: .init(leading: leading))
            case .paragraph:
                return .init(role: role, foreground: paragraphColor.flatMap(ResolvedThemeColor.init(hex:)),
                    layout: .init(firstLineIndent: px(0), before: px(0), after: px(16)))
            case .strong:
                return .init(role: role, text: .init(weight: .bolder, decoration: StyleTextDecoration.none))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .link: return .init(role: role, foreground: accent, text: .init(decoration: .underline))
            case .unorderedMarker: return .init(role: role, marker: .circle)
            case .orderedMarker: return .init(role: role, marker: .lowerRoman)
            case .unorderedList, .orderedList:
                return .init(role: role, layout: .init(indent: px(24), markerPosition: .outside))
            case .code:
                return .init(role: role, font: .menlo, size: px(15),
                    surface: .linearTwoStop(paper, accent, degrees: 35))
            case .inlineCode:
                return .init(role: role, font: .menlo, size: px(15), surface: .solid(paper))
            case .checkedMarker, .uncheckedMarker:
                return .init(role: role, foreground: ink, size: px(16), surface: .solid(paper))
            case .thematicBreak:
                return .init(role: role, foreground: accent, layout: .init(before: px(16), after: px(16)))
            case .table:
                return .init(role: role, surface: .solid(paper), layout: .init(measure: px(480)))
            default:
                if role.isHeading {
                    let size = try #require(ResolvedLength(value: 1.5, unit: .rem))
                    return .init(role: role, font: .helveticaNeue, size: size,
                        text: .init(weight: .bold))
                }
                return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink,
            rule: accent, code: paper, layout: reading, styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "9BCE99C1-5240-4DB6-8674-46D9D58F7A09")!,
                                revision: revision, name: "NR09A witness"),
        profile: profile, light: try mode(.light), dark: try mode(.dark),
        diagnostics: [.init(.fontFallback, role: .body, mode: .light, detail: "Witness diagnostic")])
}

private func encode(_ theme: Donor) throws -> Data { try JSONEncoder().encode(theme) }

private func mutation(_ theme: Donor, _ edit: (inout [String: Any]) throws -> Void) throws -> Data {
    var object = try #require(JSONSerialization.jsonObject(with: encode(theme)) as? [String: Any])
    try edit(&object)
    return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
}

private func alterRole(_ object: inout [String: Any], mode: String = "dark", role: String,
                       _ edit: (inout [String: Any]) -> Void) throws {
    var chosen = try #require(object[mode] as? [String: Any])
    var styles = try #require(chosen["styles"] as? [[String: Any]])
    let index = try #require(styles.firstIndex { ($0["role"] as? String) == role })
    edit(&styles[index])
    chosen["styles"] = styles
    object[mode] = chosen
}

@Test func donorRoleVocabularyAndPropertyMatrixAreExact() throws {
    #expect(C.DocumentStyleRole.allCases.map(\.rawValue) == DocumentStyleRole.allCases.map(\.rawValue))
    #expect(C.ThemeRoleProfile.markdownV1.roles.count == 20)
    #expect(C.ThemeRoleProfile.markdownV2.roles.count == 31)
    #expect(C.DocumentStyleRole.allCases.count == 38)
    #expect(C.DocumentStyleRole.v2CoreAdditions.count == 11)
    #expect(C.DocumentStyleRole.richContentAdditions.count == 5)
    #expect(C.DocumentStyleRole.optionalAdditions.count == 2)
    for role in DocumentStyleRole.allCases {
        let mirror = try #require(C.DocumentStyleRole(rawValue: role.rawValue))
        #expect(Set(mirror.properties.map(\.rawValue)) == Set(role.properties.map(\.rawValue)))
        #expect(mirror.coverageTier.rawValue == role.coverageTier.rawValue)
        #expect(mirror.isEditableInCurrentProfile == role.isEditableInCurrentProfile)
    }
    #expect(C.rootFontPixels == MarkdownStyleBaseline.rootFontPixels)
    #expect(Set(C.DocumentStyleProperty.allCases.map(\.rawValue)) == Set(DocumentStyleProperty.allCases.map(\.rawValue)))
}

@Test func actualDonorEncoderAndCSSProjectorShareTheAdmittedSnapshot() throws {
    for profile in [ThemeRoleProfile.markdownV1, .markdownV2] {
        let theme = try fixture(profile)
        let payload = try encode(theme)
        let snapshot = try SemanticStyleSnapshot(encodedTheme: payload)
        #expect(snapshot.theme.profile.rawValue == profile.rawValue)
        #expect(snapshot.theme.identity.id == theme.identity.id)
        #expect(snapshot.theme.diagnostics.first?.detail == "Witness diagnostic")
        for mode in [ResolvedThemeColorMode.light, .dark] {
            let css = try ReaderThemeCSSProjector.project(theme, mode: mode)
            let target = try #require(C.ResolvedThemeColorMode(rawValue: mode.rawValue))
            let actual = snapshot.mode(target)
            #expect(actual.styles.map(\.role.rawValue) == theme.mode(mode).styles.map(\.role.rawValue))
            #expect(actual.paper.hex == css.paper.hex)
            #expect(actual.style(for: .body)?.foreground?.hex == css.ink.hex)
            #expect(actual.style(for: .h1)?.size?.unit == .rem)
            #expect(actual.style(for: .h1)?.size?.value == 1.5)
            #expect(actual.style(for: .paragraph)?.layout.before?.value == 0)
            #expect(actual.style(for: .paragraph)?.foreground == nil)
            #expect(actual.style(for: .strong)?.text.decoration == C.StyleTextDecoration.none)
            #expect(actual.style(for: .strong)?.text.slant == nil)
            #expect(actual.style(for: .emphasis)?.text.weight == nil)
            #expect(actual.style(for: .orderedMarker)?.marker == .lowerRoman)
            guard case .linearTwoStop(_, _, let degrees)? = actual.style(for: .code)?.surface else {
                Issue.record("Lost donor gradient"); return
            }
            #expect(degrees == 35)
        }
        #expect(snapshot.capability(role: .paragraph, property: .size) == .pendingProjection)
        #expect(snapshot.capability(role: .image, property: .measure) ==
                (profile == .markdownV2 ? .reserved : .outsideProfile))
        #expect(snapshot.capability(role: .inlineMath, property: .size) == .outsideProfile)
        #expect(snapshot.capability(role: .paper, property: .font) == .notApplicable)
    }
}

@Test func fullSnapshotAndWindowSelectionAreValueIdentityNotRevisionOnly() throws {
    let theme = try fixture()
    let a = try SemanticStyleSnapshot(encodedTheme: encode(theme))
    let b = try SemanticStyleSnapshot(encodedTheme: encode(fixture(paragraphColor: "#112233")))
    #expect(a.theme.identity == b.theme.identity)
    #expect(a != b)
    let normal = try SemanticStyleSelection(snapshot: a, mode: .light)
    let dark = try SemanticStyleSelection(snapshot: a, mode: .dark)
    let adjusted = try SemanticStyleSelection(snapshot: a, mode: .light,
        adjustments: .init(textPercent: 125, leading: .relaxed, width: .wide))
    #expect(normal != dark && normal != adjusted)
    #expect(adjusted.adjustments.leading.ratio == 1.95)
    #expect(adjusted.adjustments.width.characterMeasure == 84)
    #expect(adjusted.resolvedMode == normal.resolvedMode)
    #expect(throws: SemanticStyleAdmissionError.invalidAdjustments) {
        try SemanticStyleSelection(snapshot: a, mode: .light, adjustments: .init(textPercent: 103))
    }
    let working = try fixture(revision: 0)
    #expect(throws: SemanticStyleAdmissionError.invalidIdentity) {
        try SemanticStyleSnapshot(encodedTheme: encode(working))
    }
    #expect(try SemanticStyleSnapshot(encodedTheme: encode(working), purpose: .working).theme.identity.revision == 0)
}

@Test func bothModesRejectInvalidRoleInventoryAndReservedValues() throws {
    let theme = try fixture()
    let duplicate = try mutation(theme) { object in
        var dark = try #require(object["dark"] as? [String: Any])
        var styles = try #require(dark["styles"] as? [[String: Any]])
        styles[1] = styles[0]
        dark["styles"] = styles
        object["dark"] = dark
    }
    #expect(throws: SemanticStyleAdmissionError.invalidProfileInventory) {
        try SemanticStyleSnapshot(encodedTheme: duplicate)
    }
    let reserved = try mutation(theme) { object in
        try alterRole(&object, role: "image") { $0["foreground"] = ["rgb": 1] }
    }
    #expect(throws: SemanticStyleAdmissionError.invalidRole(.image)) {
        try SemanticStyleSnapshot(encodedTheme: reserved)
    }
    let wrongMarker = try mutation(theme) { object in
        try alterRole(&object, role: "list.marker.unordered") { $0["marker"] = "lower-roman" }
    }
    #expect(throws: SemanticStyleAdmissionError.invalidRole(.unorderedMarker)) {
        try SemanticStyleSnapshot(encodedTheme: wrongMarker)
    }
}

@Test func decodedNumericAndUnknownFieldsCannotBypassAdmission() throws {
    let theme = try fixture()
    let huge = try mutation(theme) { object in
        try alterRole(&object, role: "heading.1") { $0["size"] = ["unit": "rem", "value": 100] }
    }
    #expect(throws: SemanticStyleAdmissionError.invalidValue(.h1, .size)) {
        try SemanticStyleSnapshot(encodedTheme: huge)
    }
    let rgb = try mutation(theme) { object in
        try alterRole(&object, role: "paragraph") { $0["foreground"] = ["rgb": 16777216] }
    }
    #expect(throws: SemanticStyleAdmissionError.invalidValue(.paragraph, .foreground)) {
        try SemanticStyleSnapshot(encodedTheme: rgb)
    }
    let unknown = try mutation(theme) { object in
        try alterRole(&object, role: "paragraph") { $0["rawCSS"] = "display:none" }
    }
    #expect(throws: SemanticStyleAdmissionError.unknownOrNoncanonicalFields) {
        try SemanticStyleSnapshot(encodedTheme: unknown)
    }
    #expect(throws: SemanticStyleAdmissionError.inputBudget) {
        try SemanticStyleSnapshot(encodedTheme: Data(count: SemanticStyleSnapshot.maximumTransferBytes + 1))
    }
}
