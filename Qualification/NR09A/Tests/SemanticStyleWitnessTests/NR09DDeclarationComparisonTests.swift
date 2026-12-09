// SPDX-License-Identifier: Apache-2.0
// NR09D.1: declaration-level cross-renderer comparison. The pinned donor
// CSS projector's actual stylesheet is evaluated by a small author-cascade
// model (selector tiers, inherit, inherited vs non-inherited properties)
// and compared per role path and property with the native Core
// projections. User-agent defaults and computed layout are out of scope
// here (NR09D.2 measures them in WebKit). This is not a pixel claim.
import CanonicalThemeWitness
import Foundation
@testable import SwiftUIMDCore
import Testing

private typealias Contract = SemanticStyleContract

// MARK: Fixtures

/// Core mirror -> donor model, field by field (the donor model is Encodable only).
private func donorTheme(_ core: Contract.ResolvedDocumentTheme) throws -> ResolvedDocumentTheme {
    func color(_ value: Contract.ResolvedThemeColor) throws -> ResolvedThemeColor {
        try #require(ResolvedThemeColor(hex: value.hex))
    }
    func length(_ value: Contract.ResolvedLength?) throws -> ResolvedLength? {
        guard let value else { return nil }
        return try #require(ResolvedLength(value: value.value, unit: value.unit == .px ? .px : .rem))
    }
    func surface(_ value: Contract.ResolvedThemeSurface?) throws -> ResolvedThemeSurface? {
        switch value {
        case .solid(let fill)?: return .solid(try color(fill))
        case .linearTwoStop(let a, let b, let degrees)?:
            return .linearTwoStop(try color(a), try color(b), degrees: degrees)
        case nil: return nil
        }
    }
    func mode(_ m: Contract.ResolvedThemeMode) throws -> ResolvedThemeMode {
        let styles: [ResolvedSemanticStyle] = try m.styles.map { s in
            let role = try #require(DocumentStyleRole(rawValue: s.role.rawValue))
            let l = s.layout
            return .init(role: role,
                font: try s.font.map { try #require(ResolvedThemeFont(rawValue: $0.rawValue)) },
                foreground: try s.foreground.map(color), size: try length(s.size),
                surface: try surface(s.surface),
                text: .init(weight: try s.text.weight.map { try #require(StyleFontWeight(rawValue: $0.rawValue)) },
                            slant: try s.text.slant.map { try #require(StyleFontSlant(rawValue: $0.rawValue)) },
                            decoration: try s.text.decoration.map {
                                try #require(StyleTextDecoration(rawValue: $0.rawValue)) }),
                layout: .init(leading: try l.leading.map { try #require(ResolvedLeading(ratio: $0.ratio)) },
                    alignment: try l.alignment.map { try #require(StyleAlignment(rawValue: $0.rawValue)) },
                    firstLineIndent: try length(l.firstLineIndent), before: try length(l.before),
                    after: try length(l.after), indent: try length(l.indent),
                    itemSpacing: try length(l.itemSpacing),
                    markerPosition: try l.markerPosition.map {
                        try #require(StyleMarkerPosition(rawValue: $0.rawValue)) },
                    measure: try length(l.measure)),
                marker: try s.marker.map { try #require(StyleMarkerKind(rawValue: $0.rawValue)) })
        }
        return .init(mode: m.mode == .light ? .light : .dark, paper: try color(m.paper),
            ink: try color(m.ink), accent: try color(m.accent), muted: try color(m.muted),
            rule: try color(m.rule), code: try color(m.code),
            layout: .init(leading: try #require(ResolvedLeading(ratio: m.layout.leading.ratio)),
                          measure: try #require(try length(m.layout.measure)),
                          paragraphSpacing: try #require(try length(m.layout.paragraphSpacing))),
            styles: styles)
    }
    return .init(identity: .init(id: core.identity.id, revision: core.identity.revision, name: core.identity.name),
        profile: try #require(ThemeRoleProfile(rawValue: core.profile.rawValue)),
        light: try mode(core.light), dark: try mode(core.dark), diagnostics: [])
}

/// Authored donor theme exercising explicit and absent values per role,
/// including the NR09B-C01 configuration (list-item font, task without font).
private func variedDonorTheme() -> ResolvedDocumentTheme {
    func px(_ value: Double) -> ResolvedLength { .init(value: value, unit: .px)! }
    func rem(_ value: Double) -> ResolvedLength { .init(value: value, unit: .rem)! }
    let leading = ResolvedLeading(ratio: 1.6)!
    func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        let light = mode == .light
        let paper = ResolvedThemeColor(hex: light ? "#FBFAF7" : "#16181C")!
        let ink = ResolvedThemeColor(hex: light ? "#1D1D1F" : "#ECECEC")!
        let accent = ResolvedThemeColor(hex: light ? "#9A3412" : "#FDBA74")!
        let muted = ResolvedThemeColor(hex: light ? "#6B7280" : "#9CA3AF")!
        let code = ResolvedThemeColor(hex: light ? "#F3F1EC" : "#22252B")!
        let styles: [ResolvedSemanticStyle] = ThemeRoleProfile.markdownV2.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .georgia, foreground: ink, size: px(17),
                text: .init(weight: .normal, slant: .normal), layout: .init(leading: leading))
            case .h1: return .init(role: role, font: .helveticaNeue, size: rem(2), text: .init(weight: .bold),
                layout: .init(before: px(8), after: px(20)))
            case .h2: return .init(role: role, foreground: accent, size: px(26), text: .init(weight: .semibold))
            case .h3: return .init(role: role, size: px(21), text: .init(weight: .bolder),
                layout: .init(leading: ResolvedLeading(ratio: 1.3)!))
            case .paragraph: return .init(role: role, size: px(18), layout: .init(after: px(14)))
            case .quote: return .init(role: role, foreground: muted, surface: .solid(code),
                text: .init(slant: .italic), layout: .init(before: px(4)))
            case .code: return .init(role: role, font: .menlo, size: px(14))
            case .inlineCode: return .init(role: role, font: .menlo, size: rem(0.875), surface: .solid(code))
            case .link: return .init(role: role, foreground: accent, text: .init(decoration: .underline))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .strikethrough: return .init(role: role, foreground: muted)
            case .listItem: return .init(role: role, font: .avenirNext, layout: .init(itemSpacing: px(6)))
            case .taskListItem: return .init(role: role, foreground: accent)
            case .unorderedList: return .init(role: role, layout: .init(indent: px(28)))
            case .unorderedMarker: return .init(role: role, marker: .disc)
            case .orderedMarker: return .init(role: role, marker: .decimal)
            case .thematicBreak: return .init(role: role, foreground: muted,
                layout: .init(before: px(12), after: px(12)))
            case .checkedMarker, .uncheckedMarker: return .init(role: role, foreground: ink, size: px(15),
                surface: .solid(paper))
            case .table: return .init(role: role, layout: .init(after: px(18)))
            case .tableHeaderRow: return .init(role: role, foreground: accent,
                surface: .linearTwoStop(code, paper, degrees: 90))
            case .tableBodyRow: return .init(role: role, surface: .solid(code))
            case .tableHeader: return .init(role: role, font: .helveticaNeue)
            case .tableBodyCell: return .init(role: role, size: px(15))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: muted,
            rule: muted, code: code,
            layout: .init(leading: leading, measure: px(680), paragraphSpacing: px(16)), styles: styles)
    }
    return .init(identity: .init(id: UUID(uuidString: "7D0D0000-0000-4000-8000-00000000D001")!,
        revision: 1, name: "NR09D varied"), profile: .markdownV2,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
}

private struct Fixture {
    let name: String
    let donor: ResolvedDocumentTheme
    let snapshot: SemanticStyleSnapshot
}

private func fixtures() throws -> [Fixture] {
    let canonical = try SemanticStyleSnapshot.canonicalDefault()
    let varied = variedDonorTheme()
    return [
        .init(name: "canonical-default", donor: try donorTheme(canonical.theme), snapshot: canonical),
        .init(name: "varied", donor: varied,
              snapshot: try SemanticStyleSnapshot(encodedTheme: JSONEncoder().encode(varied))),
    ]
}

// MARK: Author-cascade model of the donor stylesheet

private struct CSSRule {
    let selector: String
    let declarations: [(property: String, value: String)]
}

private func parseStylesheet(_ css: String) -> [CSSRule] {
    var rules: [CSSRule] = []
    var depth = 0
    for line in css.split(separator: "\n").map(String.init) {
        if line.hasPrefix("@") { depth += 1; continue }
        if depth > 0 {
            if line == "}" { depth -= 1 }
            continue // conditional media rules are not the default cascade
        }
        guard let open = line.range(of: " { "), line.hasSuffix(" }") else { continue }
        let selector = String(line[..<open.lowerBound])
        let body = line[open.upperBound..<line.index(line.endIndex, offsetBy: -2)]
        let declarations = body.split(separator: ";").compactMap { item -> (String, String)? in
            let text = item.trimmingCharacters(in: .whitespaces)
            guard let colon = text.firstIndex(of: ":") else { return nil }
            return (String(text[..<colon]), text[text.index(after: colon)...].trimmingCharacters(in: .whitespaces))
        }
        rules.append(.init(selector: selector, declarations: declarations))
    }
    return rules
}

private let taskCondition =
    #":is(.task-list-item, [data-task], :has(> input[type="checkbox"][disabled], > p > input[type="checkbox"][disabled]))"#

/// Selectors that match the element for a role in its path, with a
/// specificity tier. Equal tiers resolve by stylesheet order.
private func elementSelectors(_ role: Contract.DocumentStyleRole, parent: Contract.DocumentStyleRole?)
    -> [String: Int] {
    switch role {
    case .body: return ["main": 1]
    case .paragraph:
        var result = ["main p": 2]
        if parent == .listItem || parent == .taskListItem { result["main li > p"] = 3 }
        if parent == .taskListItem { result["main li" + taskCondition + " > p"] = 13 }
        if parent == .quote { result["main blockquote > p"] = 3 }
        return result
    case .h1: return ["main h1": 2]
    case .h2: return ["main h2": 2]
    case .h3: return ["main h3": 2]
    case .h4: return ["main h4": 2]
    case .h5: return ["main h5": 2]
    case .h6: return ["main h6": 2]
    case .quote: return ["main blockquote": 2]
    case .code: return ["main pre": 2]
    case .unorderedList: return ["main ul": 2]
    case .orderedList: return ["main ol": 2]
    case .listItem: return ["main li": 2]
    case .taskListItem: return ["main li": 2, "main li" + taskCondition: 12]
    case .table: return ["main table": 2]
    case .tableHeaderRow: return ["main table > thead > tr": 4]
    case .tableBodyRow: return ["main table > tbody > tr": 4]
    case .tableHeader: return ["main th": 2, "main th, main td": 2, "main table :is(th, td)": 3]
    case .tableBodyCell:
        return ["main th, main td": 2, "main table :is(th, td)": 3, "main table > tbody > tr > td": 5]
    case .strong: return ["main strong": 2]
    case .emphasis: return ["main em": 2]
    case .link: return ["main a": 2]
    case .strikethrough: return ["main :is(del, s)": 2]
    case .inlineCode: return ["main code:not(pre code)": 3]
    default: return [:]
    }
}

private let inheritedProperties: Set<String> =
    ["font-family", "font-size", "font-weight", "font-style", "color", "line-height"]

private struct DonorCascade {
    let rules: [CSSRule]

    /// Winning author declaration on one element, nil when none matches.
    func declared(_ property: String, selectors: [String: Int]) -> String? {
        var winner: (tier: Int, order: Int, value: String)?
        for (order, rule) in rules.enumerated() {
            guard let tier = selectors[rule.selector] else { continue }
            for d in rule.declarations where d.property == property {
                if winner == nil || tier > winner!.tier || (tier == winner!.tier && order >= winner!.order) {
                    winner = (tier, order, d.value)
                }
            }
        }
        return winner?.value
    }

    /// Computed author value along the path (`:root`, `body`, then roles).
    func computed(_ property: String, path: [Contract.DocumentStyleRole]) -> String? {
        var chain: [[String: Int]] = [[":root": 0], ["body": 1], ["main": 1]]
        var parent: Contract.DocumentStyleRole?
        for role in path {
            chain.append(elementSelectors(role, parent: parent))
            parent = role
        }
        var value: String?
        for (index, selectors) in chain.enumerated() {
            let local = declared(property, selectors: selectors)
            let isLast = index == chain.count - 1
            if !inheritedProperties.contains(property) {
                if isLast { return local == "inherit" ? value : local }
                value = local
                continue
            }
            switch local {
            case nil, "inherit"?: break
            case "bolder"?: value = String(cssBolder(Int(value ?? "400") ?? 400))
            case let v?:
                if property == "font-size" { value = pixels(v).map(format) ?? v } else { value = v }
            }
        }
        return value
    }

    private func cssBolder(_ weight: Int) -> Int {
        weight < 350 ? 400 : weight < 550 ? 700 : 900
    }

    private func pixels(_ value: String) -> Double? {
        if value.hasSuffix("rem") { return Double(value.dropLast(3)).map { $0 * 16 } }
        if value.hasSuffix("px") { return Double(value.dropLast(2)) }
        return nil
    }
}

private func format(_ value: Double) -> String {
    var text = String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), value)
    while text.last == "0" { text.removeLast() }
    if text.last == "." { text.removeLast() }
    return text
}

// MARK: Native values

private func fontCSS(_ font: Contract.ResolvedThemeFont) -> String {
    switch font {
    case .georgia: "'Georgia', serif"
    case .helveticaNeue: "'Helvetica Neue', sans-serif"
    case .menlo: "'Menlo', monospace"
    case .avenirNext: "'Avenir Next', sans-serif"
    case .timesNewRoman: "'Times New Roman', serif"
    case .arial: "'Arial', sans-serif"
    case .systemSans: "-apple-system, BlinkMacSystemFont, sans-serif"
    case .serif: "serif"
    case .sansSerif: "sans-serif"
    case .monospace: "monospace"
    }
}

private func surfaceCSS(_ surface: Contract.ResolvedThemeSurface) -> String {
    switch surface {
    case .solid(let fill): return fill.hex
    case .linearTwoStop(let a, let b, let degrees):
        var angle = (90 + degrees).truncatingRemainder(dividingBy: 360)
        if angle < 0 { angle += 360 }
        return "linear-gradient(" + format(angle) + "deg, " + a.hex + " 0%, " + b.hex + " 100%)"
    }
}

private struct NativeValues {
    let selection: SemanticStyleSelection

    func value(_ property: String, path: [Contract.DocumentStyleRole]) -> String? {
        let role = path.last!
        let full = [Contract.DocumentStyleRole.body] + path
        switch property {
        case "font-family":
            return SemanticTypographyProjection.resolve(selection: selection, rolePath: full).map { fontCSS($0.font) }
        case "font-size":
            return SemanticTypographyProjection.resolve(selection: selection, rolePath: full)
                .map { format($0.logicalFontPixels) }
        case "font-weight":
            return SemanticTypographyProjection.resolve(selection: selection, rolePath: full).map { String($0.weight) }
        case "font-style":
            return SemanticTypographyProjection.resolve(selection: selection, rolePath: full)?.slant.rawValue
        case "color":
            return SemanticPaintProjection.foreground(selection: selection, rolePath: full)?.color.hex
        case "line-height":
            return SemanticGeometryProjection.leading(selection: selection, rolePath: full).map { format($0.ratio) }
        case "margin-block-start":
            return SemanticGeometryProjection.blockSpacing(selection: selection, role: role).map { format($0.before) + "px" }
        case "margin-block-end":
            return SemanticGeometryProjection.blockSpacing(selection: selection, role: role).map { format($0.after) + "px" }
        case "background":
            switch SemanticPaintProjection.surface(selection: selection, role: role) {
            case .explicit(let fill): return surfaceCSS(fill)
            case .paletteDefault(let fill), .documentPaper(let fill): return fill.hex
            case .transparent: return "transparent"
            case .notApplicable, .outsideProfile, .reserved: return nil
            }
        default: return nil
        }
    }
}

// MARK: Comparison

private let comparedPaths: [[Contract.DocumentStyleRole]] = [
    [.paragraph], [.h1], [.h2], [.h3], [.h4], [.h5], [.h6], [.quote], [.quote, .paragraph], [.code],
    [.paragraph, .strong], [.paragraph, .emphasis], [.paragraph, .link], [.paragraph, .strikethrough],
    [.paragraph, .inlineCode], [.unorderedList], [.orderedList],
    [.unorderedList, .listItem], [.unorderedList, .listItem, .paragraph],
    [.unorderedList, .taskListItem], [.unorderedList, .taskListItem, .paragraph],
    [.table], [.table, .tableHeaderRow, .tableHeader], [.table, .tableBodyRow, .tableBodyCell],
]

private let textProperties = ["font-family", "font-size", "font-weight", "font-style", "color", "line-height"]
private let blockProperties = ["margin-block-start", "margin-block-end", "background"]
private let blockRoles: Set<Contract.DocumentStyleRole> = [.paragraph, .h1, .h2, .h3, .h4, .h5, .h6,
    .quote, .code, .unorderedList, .orderedList, .table]

struct NR09DComparisonRecord: Hashable, Codable {
    let fixture: String
    let mode: String
    let path: String
    let property: String
    let donor: String
    let native: String
    /// Both sides declaring no surface (user agent initial, no native
    /// projection) is agreement, not a difference.
    var equal: Bool {
        (donor == Self.userAgent && native == Self.notProjected) || normalize(donor) == normalize(native)
    }
    static let userAgent = "(user agent)"
    static let notProjected = "(not projected)"
}

private func normalize(_ value: String) -> String {
    let v = value.replacingOccurrences(of: "px", with: "")
    if let number = Double(v) { return format(number) }
    return value.uppercased()
}

private func comparisonRecords() throws -> [NR09DComparisonRecord] {
    var records: [NR09DComparisonRecord] = []
    for fixture in try fixtures() {
        for mode in [Contract.ResolvedThemeColorMode.light, .dark] {
            let css = try ReaderThemeCSSProjector.project(fixture.donor, mode: mode == .light ? .light : .dark).stylesheet
            let cascade = DonorCascade(rules: parseStylesheet(css))
            let native = NativeValues(selection: try SemanticStyleSelection(snapshot: fixture.snapshot, mode: mode))
            for path in comparedPaths {
                var properties = textProperties
                if let last = path.last, blockRoles.contains(last) { properties += blockProperties }
                for property in properties {
                    let donorValue = cascade.computed(property, path: path) ?? NR09DComparisonRecord.userAgent
                    let nativeValue = native.value(property, path: path) ?? NR09DComparisonRecord.notProjected
                    records.append(.init(fixture: fixture.name, mode: mode.rawValue,
                        path: path.map(\.rawValue).joined(separator: " > "), property: property,
                        donor: donorValue, native: nativeValue))
                }
            }
        }
    }
    return records
}

/// Every declaration-level difference, explicitly classified. A new or
/// vanished difference fails the test; nothing is silently accepted.
private let expectedDifferences: [String: String] = {
    // NR09B-C01, owner decision 2026-12-09: the native contract is kept. A
    // task item is a list item plus its explicit task values; the donor's
    // `font-family: inherit` for an absent task value skips the list-item
    // declaration on the same element. Recorded as a donor defect.
    let c01 = "NR09B-C01: native list-item base kept (owner decision); donor resets to the list"
    var result: [String: String] = [:]
    for mode in ["light", "dark"] {
        for path in ["list.unordered > list.task-item", "list.unordered > list.task-item > paragraph"] {
            result["varied|\(mode)|\(path)|font-family"] = c01
        }
    }
    return result
}()

private func key(_ r: NR09DComparisonRecord) -> String {
    "\(r.fixture)|\(r.mode)|\(r.path)|\(r.property)"
}

@Test func nr09dDeclarationComparisonMatchesClassifiedDifferences() throws {
    let records = try comparisonRecords()
    #expect(records.count == 756)
    let differences = records.filter { !$0.equal }
    var found: [String: String] = [:]
    for r in differences { found[key(r)] = "donor \(r.donor) / native \(r.native)" }
    let unexpected = found.keys.filter { expectedDifferences[$0] == nil }.sorted()
    let vanished = expectedDifferences.keys.filter { found[$0] == nil }.sorted()
    #expect(unexpected.isEmpty, "Unclassified: \(unexpected.map { "\($0): \(found[$0]!)" }.joined(separator: "\n"))")
    #expect(vanished.isEmpty, "Vanished: \(vanished)")

    if let out = ProcessInfo.processInfo.environment["NR09D_MATRIX_OUT"] {
        try writeMatrix(records, to: URL(fileURLWithPath: out))
    }
}

private func writeMatrix(_ records: [NR09DComparisonRecord], to url: URL) throws {
    let equal = records.filter(\.equal).count
    var lines = ["# NR09D.1 declaration matrix",
                 "",
                 "<!-- Generated by NR09DDeclarationComparisonTests with NR09D_MATRIX_OUT. Do not edit. -->",
                 "",
                 "Donor values come from an author-cascade model of the pinned donor stylesheet;",
                 "native values come from the Core projections. User-agent defaults are out of scope (D.2).",
                 "",
                 "\(records.count) comparisons: \(equal) equal, \(records.count - equal) classified differences.",
                 "",
                 "| Fixture | Mode | Path | Property | Donor (author cascade) | Native | Result |",
                 "| --- | --- | --- | --- | --- | --- | --- |"]
    for r in records {
        let result = r.equal ? "equal" : (expectedDifferences[key(r)] ?? "UNCLASSIFIED")
        lines.append("| \(r.fixture) | \(r.mode) | \(r.path) | \(r.property) | `\(r.donor)` | `\(r.native)` | \(result) |")
    }
    try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
}
