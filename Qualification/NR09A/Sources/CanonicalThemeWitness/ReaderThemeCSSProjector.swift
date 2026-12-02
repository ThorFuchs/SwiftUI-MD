import Foundation

/// Window-local overrides. Font sizes scale once; root and layout lengths do not.
public struct ReaderThemeAdjustments: Equatable, Sendable {
    public enum Leading: String, CaseIterable, Sendable {
        case themeDefault, tight, normal, relaxed
        public var ratio: Double? {
            switch self {
            case .themeDefault: nil
            case .tight: 1.45
            case .normal: 1.70
            case .relaxed: 1.95
            }
        }
    }
    public enum Width: String, CaseIterable, Sendable {
        case themeDefault, narrow, standard, wide
        public var characterMeasure: Int? {
            switch self {
            case .themeDefault: nil
            case .narrow: 52
            case .standard: 68
            case .wide: 84
            }
        }
        fileprivate var measure: String? { characterMeasure.map { String($0) + "ch" } }
    }
    public let textPercent: Int
    public let leading: Leading
    public let width: Width
    public init(textPercent: Int = 100, leading: Leading = .themeDefault, width: Width = .themeDefault) {
        self.textPercent = textPercent; self.leading = leading; self.width = width
    }
}

public enum ReaderThemeCSSFailure: Error, Equatable, Sendable {
    case invalidSnapshot, invalidAdjustments, budget
    case invalidRole(DocumentStyleRole)
    case invalidValue(DocumentStyleRole, DocumentStyleProperty)
}

/// Only the projector can construct this overlay. No caller CSS.
/// Geometry comparison is conservative, not measured WebKit layout.
public struct ReaderThemeCSSProjection: Equatable, Sendable {
    public let identity: ThemeRevisionIdentity
    public let mode: ResolvedThemeColorMode
    public let stylesheet: String
    public let geometryKey: String
    public let paper: ResolvedThemeColor
    public let ink: ResolvedThemeColor
    public let diagnostics: [ThemeProjectionDiagnostic]

    fileprivate init(identity: ThemeRevisionIdentity, mode: ResolvedThemeColorMode,
                     stylesheet: String, geometryKey: String, paper: ResolvedThemeColor,
                     ink: ResolvedThemeColor, diagnostics: [ThemeProjectionDiagnostic]) {
        self.identity = identity; self.mode = mode; self.stylesheet = stylesheet
        self.geometryKey = geometryKey; self.paper = paper; self.ink = ink
        self.diagnostics = diagnostics
    }
    public func affectsGeometry(comparedTo other: Self) -> Bool {
        geometryKey != other.geometryKey
    }
}

/// Fixed selectors and typed renderer values, never a raw CSS entry point.
/// The overlay is shared by both admitted Continuous Reader transports.
public enum ReaderThemeCSSProjector {
    public static let maximumStylesheetBytes = 32 * 1024

    public static func project(_ theme: ResolvedDocumentTheme, mode: ResolvedThemeColorMode,
                               adjustments: ReaderThemeAdjustments = .init()) throws -> ReaderThemeCSSProjection {
        try project(theme, mode: mode, adjustments: adjustments, allowsUnsaved: false)
    }

    /// Only for an explicitly unsaved style workspace; no revision promotion.
    public static func projectWorking(_ theme: ResolvedDocumentTheme, mode: ResolvedThemeColorMode,
                                      adjustments: ReaderThemeAdjustments = .init()) throws -> ReaderThemeCSSProjection {
        try project(theme, mode: mode, adjustments: adjustments, allowsUnsaved: true)
    }

    private static func project(_ theme: ResolvedDocumentTheme, mode: ResolvedThemeColorMode,
                                adjustments: ReaderThemeAdjustments, allowsUnsaved: Bool) throws -> ReaderThemeCSSProjection {
        guard (85...135).contains(adjustments.textPercent), adjustments.textPercent.isMultiple(of: 5) else {
            throw ReaderThemeCSSFailure.invalidAdjustments
        }
        guard theme.identity.revision >= (allowsUnsaved ? 0 : 1),
              theme.light.mode == .light, theme.dark.mode == .dark,
              theme.diagnostics.count <= 256 else { throw ReaderThemeCSSFailure.invalidSnapshot }
        // Public resolved initializers are not admission proofs. Check both modes.
        let light = try validatedStyles(theme.light, profile: theme.profile)
        let dark = try validatedStyles(theme.dark, profile: theme.profile)
        let chosen = theme.mode(mode)
        let styles = mode == .light ? light : dark
        guard let body = styles[.body], let ink = body.foreground else {
            throw ReaderThemeCSSFailure.invalidRole(.body)
        }
        var sheet = Sheet()
        sheet.rule(":root", [
            .layout("font-size", number(MarkdownStyleBaseline.rootFontPixels) + "px"),
            .layout("font-family", body.font.map(font) ?? "serif"),
            .layout("font-weight", weight(MarkdownStyleBaseline.baseWeight)),
            .layout("font-style", MarkdownStyleBaseline.baseSlant.rawValue),
            .layout("line-height", number(chosen.layout.leading.ratio)),
            .paint("color-scheme", mode.rawValue), .paint("background-color", chosen.paper.hex),
            .paint("color", ink.hex), .paint("--muted", chosen.muted.hex),
            .paint("--rule", chosen.rule.hex), .paint("--code", chosen.code.hex),
            .paint("--accent", chosen.accent.hex), .paint("--vm-quote", chosen.paper.hex)
        ])
        sheet.rule("body", [
            .layout("display", "block"), .layout("margin", "0"), .layout("padding", "0"),
            .paint("background-color", chosen.paper.hex), .paint("color", ink.hex)
        ])
        let scale = Double(adjustments.textPercent) / 100
        sheet.rule("main", [
            .layout("display", "block"), .layout("text-align", "start"), .layout("text-indent", "0px"),
            .layout("max-width", adjustments.width.measure ?? length(chosen.layout.measure)),
            .layout("line-height", number(adjustments.leading.ratio ?? chosen.layout.leading.ratio))
        ] + text(body, scale: scale))

        // V1 emission remains unchanged. V2 adds only admitted role rules.
        for role in theme.profile.editableRoles where role != .paper && role != .body {
            guard let style = styles[role] else { throw ReaderThemeCSSFailure.invalidRole(role) }
            if DocumentStyleRole.tableRoles.contains(role) && role != .tableHeader { continue }
            let l = style.layout
            if role == .checkedMarker || role == .uncheckedMarker {
                guard let color = style.foreground, let size = style.size, let fill = style.surface else {
                    throw ReaderThemeCSSFailure.invalidRole(role)
                }
                let selector = taskCheckboxSelector(checked: role == .checkedMarker)
                var d: [Declaration] = [
                    .layout("appearance", "none"), .layout("-webkit-appearance", "none"),
                    .layout("display", "inline-grid"), .layout("place-content", "center"),
                    .layout("box-sizing", "border-box"), .layout("font-size", length(size, scale: scale)),
                    .layout("inline-size", "1em"), .layout("block-size", "1em"),
                    .layout("margin", "0 0.4em 0 0"), .layout("vertical-align", "middle"),
                    .layout("border", "1px solid currentColor"), .paint("color", color.hex),
                    .paint("border-radius", "2px"), .paint("opacity", "1"),
                    .paint("pointer-events", "none")
                ]
                switch fill {
                case .solid(let color): d.append(.paint("background", color.hex))
                case .linearTwoStop(let a, let b, let degrees):
                    let angle = (90 + degrees).truncatingRemainder(dividingBy: 360)
                    d.append(.paint("background", "linear-gradient(" + number(angle < 0 ? angle + 360 : angle)
                        + "deg, " + a.hex + " 0%, " + b.hex + " 100%)"))
                }
                sheet.rule(selector, d)
                if role == .checkedMarker {
                    // Visual glyph only; original disabled checkbox retains
                    // checked state and accessibility semantics. No JS or URL.
                    sheet.rule(selector + "::before", [
                        .paint("content", "\"\""), .layout("display", "block"),
                        .layout("inline-size", "0.5em"), .layout("block-size", "0.28em"),
                        .layout("border-inline-start", "2px solid currentColor"),
                        .layout("border-block-end", "2px solid currentColor"),
                        .paint("transform", "rotate(-45deg)")
                    ])
                }
                continue
            }
            if role == .thematicBreak {
                guard let color = style.foreground, let before = l.before, let after = l.after else {
                    throw ReaderThemeCSSFailure.invalidRole(role)
                }
                sheet.rule(selector(for: role), [
                    .layout("display", "block"), .layout("height", "0px"), .layout("padding", "0px"),
                    .layout("border", "0"), .layout("border-block-start-width", "1px"),
                    .layout("border-block-start-style", "solid"),
                    .paint("border-block-start-color", color.hex),
                    .layout("margin-inline", "0px"),
                    .layout("margin-block-start", length(before)),
                    .layout("margin-block-end", length(after))
                ])
                continue
            }
            if role.isList {
                let tag = role == .orderedList ? "ol" : "ul"
                sheet.rule("main " + tag, [
                    .layout("display", "block"), .layout("margin-inline", "0px"),
                    .layout("padding-block", "0px"), .layout("padding-inline-end", "0px"),
                    .layout("padding-inline-start", l.indent.map { length($0) } ?? "24px"),
                    .layout("margin-block-start", l.before.map { length($0) } ?? "0px"),
                    .layout("margin-block-end", l.after.map { length($0) } ?? length(chosen.layout.paragraphSpacing))
                ])
                if l.after == nil { sheet.rule("main li > " + tag, [.layout("margin-block-end", "0px")]) }
                continue
            }
            if role.isMarker {
                let ordered = role == .orderedMarker
                guard let parent = styles[ordered ? .orderedList : .unorderedList] else {
                    throw ReaderThemeCSSFailure.invalidRole(role)
                }
                let li = itemSelector(ordered: ordered)
                sheet.rule(li, [
                    .layout("list-style-type", (style.marker ?? (ordered ? .decimal : .disc)).rawValue),
                    .layout("list-style-position", (parent.layout.markerPosition ?? .outside).rawValue)
                ])
                // Real counters and start attributes, not generated content.
                sheet.rule(li + "::marker", text(style, scale: scale, marker: true))
                continue
            }
            var declarations = text(style, scale: scale)
            if role == .strikethrough {
                declarations.append(.paint("text-decoration-line", "line-through"))
            } else if role == .inlineCode {
                declarations += [.layout("display", "inline"), .layout("padding", "0.1em 0.25em"),
                                 .paint("border-radius", "4px")]
            }
            if role.isHeading || role == .paragraph || role == .quote || role == .code {
                declarations += [.layout("display", "block"), .layout("margin-inline", "0px")]
            } else if role == .listItem {
                // Keep native list counters; task-specific markers remain excluded.
                declarations += [.layout("display", "list-item"), .layout("margin", "0px"),
                                 .layout("padding", "0px")]
            } else if role == .taskListItem {
                // Preserve list-item counter participation in mixed ordered lists.
                // Only suppress its ordinary marker, not the native checkbox.
                declarations += [.layout("display", "list-item"), .layout("list-style-type", "none"),
                                 .layout("margin", "0px"), .layout("padding", "0px")]
            }
            if let alignment = l.alignment { declarations.append(.layout("text-align", alignment.rawValue)) }
            if let indent = l.firstLineIndent { declarations.append(.layout("text-indent", length(indent))) }
            else if role == .paragraph { declarations.append(.layout("text-indent", "inherit")) }
            if let before = l.before ?? MarkdownStyleBaseline.before(role) {
                declarations.append(.layout("margin-block-start", length(before)))
            }
            if let after = l.after ?? MarkdownStyleBaseline.after(role, paragraphSpacing: chosen.layout.paragraphSpacing) {
                declarations.append(.layout("margin-block-end", length(after)))
            }
            if let leading = adjustments.leading.ratio, [.paragraph, .listItem, .quote, .taskListItem].contains(role) {
                declarations.append(.layout("line-height", number(leading)))
            } else if let leading = l.leading {
                declarations.append(.layout("line-height", number(leading.ratio)))
            } else if role.isHeading {
                declarations.append(.layout("line-height", number(MarkdownStyleBaseline.headingLeading.ratio)))
            }
            if let fill = style.surface {
                switch fill {
                case .solid(let color): declarations.append(.paint("background", color.hex))
                case .linearTwoStop(let a, let b, let degrees):
                    // Native zero points right; CSS 90 degrees points right.
                    let angle = (90 + degrees).truncatingRemainder(dividingBy: 360)
                    declarations.append(.paint("background", "linear-gradient(" + number(angle < 0 ? angle + 360 : angle)
                        + "deg, " + a.hex + " 0%, " + b.hex + " 100%)"))
                }
            } else if role == .code {
                declarations.append(.paint("background", chosen.code.hex))
            } else if role == .quote {
                declarations.append(.paint("background", chosen.paper.hex))
            } else if role == .tableHeader {
                declarations.append(.paint("background", "transparent"))
            }
            sheet.rule(selector(for: role), declarations)
            if role == .listItem {
                sheet.rule("main li + li", [.layout("margin-block-start", l.itemSpacing.map { length($0) } ?? "4px")])
            } else if role == .taskListItem {
                sheet.rule("main li + li" + taskItemCondition, [
                    .layout("margin-block-start", l.itemSpacing.map { length($0) } ?? "4px")
                ])
            }
        }
        // Loose list/quote paragraphs honor explicit immediate parent
        // typography; ordinary paragraph properties remain independent.
        var contextualParents: [(DocumentStyleRole, String)] =
            [(.listItem, "main li > p"), (.quote, "main blockquote > p")]
        if theme.profile == .markdownV2 {
            contextualParents.append((.taskListItem, "main li" + taskItemCondition + " > p"))
        }
        for (role, target) in contextualParents {
            guard let parent = styles[role] else { throw ReaderThemeCSSFailure.invalidRole(role) }
            var inherited: [Declaration] = []
            if parent.font != nil { inherited.append(.layout("font-family", "inherit")) }
            if parent.size != nil { inherited.append(.layout("font-size", "inherit")) }
            if parent.foreground != nil { inherited.append(.paint("color", "inherit")) }
            if parent.text.weight != nil { inherited.append(.layout("font-weight", "inherit")) }
            if parent.text.slant != nil { inherited.append(.layout("font-style", "inherit")) }
            if parent.layout.alignment != nil { inherited.append(.layout("text-align", "inherit")) }
            if parent.layout.leading != nil || adjustments.leading.ratio != nil {
                inherited.append(.layout("line-height", "inherit"))
            }
            if role == .listItem || role == .taskListItem { inherited.append(.layout("text-indent", "0px")) }
            sheet.rule(target, inherited)
        }
        sheet.rule("main li > p:first-child", [.layout("margin-block-start", "0px")])
        sheet.rule("main li > p:last-child", [.layout("margin-block-end", "0px")])
        // Do not override highlighted descendant spans or table alignment.
        sheet.rule("main pre code", [
            .layout("font-family", "inherit"), .layout("font-size", "inherit"),
            .layout("font-weight", "inherit"), .layout("font-style", "inherit"),
            .paint("color", "inherit"), .paint("background", "transparent"), .layout("padding", "0")
        ])
        sheet.rule("main blockquote", [
            .layout("border-inline-start-width", "3px"), .layout("border-inline-start-style", "solid"),
            .layout("padding-inline-start", "16px"), .layout("padding-inline-end", "0px"),
            .layout("padding-block", "8px"), .paint("border-inline-start-color", chosen.accent.hex)
        ])
        sheet.rule("main pre", [
            .layout("margin-block-start", "0px"), .layout("margin-block-end", length(chosen.layout.paragraphSpacing)),
            .layout("padding", "16px"), .layout("white-space", "pre"), .layout("overflow-x", "auto"),
            .paint("border-radius", "8px")
        ])
        sheet.rule("main th, main td", [
            .layout("border-bottom-width", "1px"), .layout("border-bottom-style", "solid"),
            .layout("padding", "8px 9.6px"), .paint("border-bottom-color", "var(--rule)")
        ])
        if theme.profile == .markdownV2 {
            try projectTables(styles: styles, mode: chosen, textScale: scale, sheet: &sheet)
        }
        let css = "/* ViewMarkdown resolved Theme overlay v1. */\n" + sheet.css.joined(separator: "\n")
            + "\n@media (prefers-contrast: more) {\n  :root { --muted: currentColor; --rule: currentColor; }\n"
            + "  main a { text-decoration-line: underline; }\n}\n"
        guard css.utf8.count <= maximumStylesheetBytes else { throw ReaderThemeCSSFailure.budget }
        return ReaderThemeCSSProjection(identity: theme.identity, mode: mode, stylesheet: css,
            geometryKey: sheet.geometry.joined(separator: "\n"), paper: chosen.paper, ink: ink,
            diagnostics: theme.diagnostics.filter { $0.mode == mode })
    }

    private static func projectTables(styles: [DocumentStyleRole: ResolvedSemanticStyle],
                                      mode: ResolvedThemeMode, textScale: Double, sheet: inout Sheet) throws {
        guard let table = styles[.table], let header = styles[.tableHeaderRow],
              let row = styles[.tableBodyRow], let cell = styles[.tableBodyCell] else {
            throw ReaderThemeCSSFailure.invalidSnapshot
        }
        func paint(_ style: ResolvedSemanticStyle) -> [Declaration] {
            switch style.surface {
            case .solid(let fill): return [.paint("background", fill.hex)]
            case .linearTwoStop(let start, let end, let degrees):
                let angle = (90 + degrees).truncatingRemainder(dividingBy: 360)
                return [.paint("background", "linear-gradient(" + number(angle < 0 ? angle + 360 : angle)
                    + "deg, " + start.hex + " 0%, " + end.hex + " 100%)")]
            case nil: return [.paint("background", "transparent")]
            }
        }
        let headerRow = "main table > thead > tr"
        let bodyRow = "main table > tbody > tr"
        let ruleWidth = number(MarkdownStyleBaseline.tableRuleWidth) + "px"
        let padding = number(MarkdownStyleBaseline.tableCellPaddingBlock) + "px "
            + number(MarkdownStyleBaseline.tableCellPaddingInline) + "px"
        let width = table.layout.measure.map { "min(100%, " + length($0) + ")" } ?? "100%"
        sheet.rule("main table", [
            .layout("width", width), .layout("table-layout", "auto"), .layout("border-collapse", "collapse"),
            .layout("font-size", "inherit"), .layout("margin-inline", "0px"),
            .layout("margin-block-start", table.layout.before.map { length($0) } ?? "0px"),
            .layout("margin-block-end", length(table.layout.after ?? mode.layout.paragraphSpacing)),
            .layout("border-style", "solid"), .layout("border-width", ruleWidth),
            .paint("border-color", "var(--rule)")
        ] + paint(table))
        sheet.rule(headerRow, [.paint("color", header.foreground?.hex ?? "inherit")] + paint(header))
        sheet.rule(bodyRow, [.paint("color", row.foreground?.hex ?? "inherit"),
                             .paint("background", "transparent")])
        sheet.rule(bodyRow + ":nth-child(odd)", paint(row))
        sheet.rule(bodyRow + " > td", text(cell, scale: textScale) + paint(cell))
        sheet.rule("main table :is(th, td)", [
            .layout("padding", padding), .layout("border-bottom-width", ruleWidth),
            .layout("text-align", "left")
        ])
        // GFM may express its source alignment as an HTML attribute or inline style.
        for alignment in ["left", "center", "right"] {
            sheet.rule("main table :is(th, td)[align=\"" + alignment + "\"]",
                       [.layout("text-align", alignment)])
        }
    }

    // cmark emits disabled checkbox inputs; scope direct children and
    // immediate paragraph children only (never match an ancestor of a nested task).
    private static let taskItemCondition =
        #":is(.task-list-item, [data-task], :has(> input[type="checkbox"][disabled], > p > input[type="checkbox"][disabled]))"#

    private static func taskCheckboxSelector(checked: Bool) -> String {
        #"main :is(li > input[type="checkbox"][disabled], li > p > input[type="checkbox"][disabled])"# +
            (checked ? ":checked" : ":not(:checked)")
    }

    private static func itemSelector(ordered: Bool) -> String {
        (ordered ? "main ol > li" : "main ul > li")
            + #":not(:where(.task-list-item, [data-task], :has(> input[type="checkbox"], > p > input[type="checkbox"])))"#
    }
    private static func selector(for role: DocumentStyleRole) -> String {
        switch role {
        case .paper: ":root"
        case .body: "main"
        case .paragraph: "main p"
        case .h1: "main h1"
        case .h2: "main h2"
        case .h3: "main h3"
        case .h4: "main h4"
        case .h5: "main h5"
        case .h6: "main h6"
        case .link: "main a"
        case .strong: "main strong"
        case .emphasis: "main em"
        case .quote: "main blockquote"
        case .code: "main pre"
        case .tableHeader: "main th"
        case .unorderedList: "main ul"
        case .orderedList: "main ol"
        case .listItem: "main li"
        case .unorderedMarker: itemSelector(ordered: false) + "::marker"
        case .orderedMarker: itemSelector(ordered: true) + "::marker"
        case .strikethrough: "main :is(del, s)"
        case .inlineCode: "main code:not(pre code)"
        case .thematicBreak: "main hr"
        case .taskListItem: "main li" + taskItemCondition
        case .checkedMarker: taskCheckboxSelector(checked: true)
        case .uncheckedMarker: taskCheckboxSelector(checked: false)
        case .table, .tableHeaderRow,
             .tableBodyRow, .tableBodyCell, .image, .inlineMath, .displayMath,
             .diagram, .rendererDiagnostic, .unsupportedContent, .footnote, .footnoteReference:
            // Unreachable after the v1 emission gate; never use an
            // all-elements selector for an unadmitted role.
            ":not(*)"
        }
    }

    private struct Declaration {
        let property: String
        let value: String
        let geometric: Bool
        static func paint(_ property: String, _ value: String) -> Self {
            .init(property: property, value: value, geometric: false)
        }
        static func layout(_ property: String, _ value: String) -> Self {
            .init(property: property, value: value, geometric: true)
        }
        var css: String { property + ": " + value + ";" }
    }
    private struct Sheet {
        var css: [String] = []
        var geometry: [String] = []
        mutating func rule(_ selector: String, _ declarations: [Declaration]) {
            guard !declarations.isEmpty else { return }
            css.append(selector + " { " + declarations.map(\.css).joined(separator: " ") + " }")
            let layout = declarations.filter(\.geometric)
            if !layout.isEmpty {
                geometry.append(selector + " { " + layout.map(\.css).joined(separator: " ") + " }")
            }
        }
    }
    private static func number(_ value: Double) -> String {
        var result = String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value == 0 ? 0 : value)
        while result.last == "0" { result.removeLast() }
        if result.last == "." { result.removeLast() }
        return result == "-0" ? "0" : result
    }
    private static func length(_ value: ResolvedLength, scale: Double = 1) -> String {
        number(value.value * scale) + value.unit.rawValue
    }
    private static func font(_ value: ResolvedThemeFont) -> String {
        switch value {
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
    private static func weight(_ value: StyleFontWeight) -> String {
        switch value {
        case .normal: "400"
        case .medium: "500"
        case .semibold: "600"
        case .bold: "700"
        case .bolder: "bolder"
        }
    }
    private static func text(_ style: ResolvedSemanticStyle, scale: Double, marker: Bool = false) -> [Declaration] {
        var result: [Declaration] = [
            .layout("font-family", style.font.map(font) ?? "inherit"),
            .layout("font-size", style.size.map { length($0, scale: scale) } ?? "inherit"),
            .layout("font-weight", style.text.weight.map(weight) ??
                (style.role == .body ? weight(MarkdownStyleBaseline.baseWeight) :
                 style.role == .tableHeader ? "700" : "inherit")),
            .paint("color", style.foreground?.hex ?? "inherit")
        ]
        if !marker {
            result.append(.layout("font-style", style.text.slant?.rawValue ??
                (style.role == .body ? MarkdownStyleBaseline.baseSlant.rawValue : "inherit")))
            if let decoration = style.text.decoration {
                result.append(.paint("text-decoration-line", decoration.rawValue))
            }
        }
        return result
    }

    private static func validatedStyles(_ mode: ResolvedThemeMode, profile: ThemeRoleProfile) throws -> [DocumentStyleRole: ResolvedSemanticStyle] {
        guard mode.styles.count == profile.roles.count,
              Set(mode.styles.map(\.role)) == Set(profile.roles) else {
            throw ReaderThemeCSSFailure.invalidSnapshot
        }
        var index: [DocumentStyleRole: ResolvedSemanticStyle] = [:]
        for style in mode.styles {
            let role = style.role
            guard index.updateValue(style, forKey: role) == nil else { throw ReaderThemeCSSFailure.invalidRole(role) }
            if !role.isEditableInCurrentProfile {
                guard style == ResolvedSemanticStyle(role: role) else {
                    throw ReaderThemeCSSFailure.invalidRole(role)
                }
                continue
            }
            let l = style.layout
            var properties = style.text.properties
            if style.font != nil { properties.insert(.font) }
            if style.foreground != nil { properties.insert(.foreground) }
            if style.size != nil { properties.insert(.size) }
            if style.surface != nil { properties.insert(.surface) }
            if style.marker != nil { properties.insert(.markerKind) }
            if l.leading != nil { properties.insert(.leading) }
            if l.alignment != nil { properties.insert(.alignment) }
            if l.firstLineIndent != nil { properties.insert(.firstLineIndent) }
            if l.before != nil { properties.insert(.before) }
            if l.after != nil { properties.insert(.after) }
            if l.indent != nil { properties.insert(.indent) }
            if l.itemSpacing != nil { properties.insert(.itemSpacing) }
            if l.markerPosition != nil { properties.insert(.markerPosition) }
            if let measure = l.measure {
                guard role == .table, measure.value >= (measure.unit == .px ? 160 : 10) else {
                    throw ReaderThemeCSSFailure.invalidValue(role, .measure)
                }
                properties.insert(.measure)
            }
            guard properties.isSubset(of: role.properties),
                  style.marker.map({ $0.isAllowed(for: role) }) ?? true else {
                throw ReaderThemeCSSFailure.invalidRole(role)
            }
            if let size = style.size {
                let bounds: ClosedRange<Double> = size.unit == .px ? 6...128 : 0.375...8
                guard bounds.contains(size.value) else { throw ReaderThemeCSSFailure.invalidValue(role, .size) }
            }
            for (property, value) in [(DocumentStyleProperty.firstLineIndent, l.firstLineIndent),
                (.before, l.before), (.after, l.after), (.indent, l.indent), (.itemSpacing, l.itemSpacing)] {
                if let value, value.value > (value.unit == .px ? 512 : 32) {
                    throw ReaderThemeCSSFailure.invalidValue(role, property)
                }
            }
            if case .linearTwoStop(_, _, let angle)? = style.surface {
                guard angle.isFinite, (-360...360).contains(angle) else {
                    throw ReaderThemeCSSFailure.invalidValue(role, .surface)
                }
            }
        }
        if profile == .markdownV2 {
            guard let inline = index[.inlineCode], inline.font != nil, inline.size != nil,
                  inline.surface != nil, let rule = index[.thematicBreak],
                  rule.foreground != nil, rule.layout.before != nil, rule.layout.after != nil,
                  let checked = index[.checkedMarker], checked.foreground != nil,
                  checked.size != nil, checked.surface != nil,
                  let unchecked = index[.uncheckedMarker], unchecked.foreground != nil,
                  unchecked.size != nil, unchecked.surface != nil else {
                throw ReaderThemeCSSFailure.invalidSnapshot
            }
        }
        guard index[.paper]?.foreground == mode.paper,
              let body = index[.body], body.font != nil, body.foreground != nil, body.size != nil,
              body.layout.leading == mode.layout.leading,
              mode.layout.measure.value >= (mode.layout.measure.unit == .px ? 160 : 10),
              mode.layout.paragraphSpacing.value <= (mode.layout.paragraphSpacing.unit == .px ? 512 : 32),
              index[.strong]?.text.weight != nil, index[.emphasis]?.text.slant != nil,
              index[.unorderedMarker]?.marker != nil, index[.orderedMarker]?.marker != nil else {
            throw ReaderThemeCSSFailure.invalidSnapshot
        }
        return index
    }
}
