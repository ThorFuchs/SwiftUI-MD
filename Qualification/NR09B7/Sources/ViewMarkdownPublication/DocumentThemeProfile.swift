import Foundation

// TB01 role IDs are presentation semantics, not Markdown or CSS selectors.
public enum DocumentStyleRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case paper = "document.paper"
    case body = "body"
    case h1 = "heading.1"
    case h2 = "heading.2"
    case h3 = "heading.3"
    case h4 = "heading.4"
    case h5 = "heading.5"
    case h6 = "heading.6"
    case link = "link"
    case quote = "blockquote"
    case code = "code-block"
    case tableHeader = "table.header-cell"
    case paragraph = "paragraph"
    case strong = "strong"
    case emphasis = "emphasis"
    case unorderedList = "list.unordered"
    case orderedList = "list.ordered"
    case listItem = "list.item"
    case unorderedMarker = "list.marker.unordered"
    case orderedMarker = "list.marker.ordered"

    // Profile v2 Core: stable IDs, reserved until their renderer gates.
    case strikethrough
    case inlineCode = "inline-code"
    case thematicBreak = "thematic-break"
    case taskListItem = "list.task-item"
    case checkedMarker = "list.marker.checked"
    case uncheckedMarker = "list.marker.unchecked"
    case table
    case tableHeaderRow = "table.header-row"
    case tableBodyRow = "table.body-row"
    case tableBodyCell = "table.body-cell"
    case image

    // Cataloged, but not active Core slots.
    case inlineMath = "math.inline"
    case displayMath = "math.display"
    case diagram
    case rendererDiagnostic = "renderer-diagnostic"
    case unsupportedContent = "unsupported-content-placeholder"
    case footnote
    case footnoteReference = "footnote.reference"

    public var id: String { rawValue }

    public static let v1Roles: [Self] = [
        .paper, .body, .h1, .h2, .h3, .h4, .h5, .h6, .link, .quote,
        .code, .tableHeader, .paragraph, .strong, .emphasis,
        .unorderedList, .orderedList, .listItem, .unorderedMarker, .orderedMarker
    ]
    public static let v2CoreAdditions: [Self] = [
        .strikethrough, .inlineCode, .thematicBreak, .taskListItem,
        .checkedMarker, .uncheckedMarker, .table, .tableHeaderRow,
        .tableBodyRow, .tableBodyCell, .image
    ]
    public static let richContentAdditions: [Self] = [
        .inlineMath, .displayMath, .diagram, .rendererDiagnostic, .unsupportedContent
    ]
    public static let optionalAdditions: [Self] = [.footnote, .footnoteReference]

    public var coverageTier: SemanticCoverageTier {
        if Self.v1Roles.contains(self) { return .existing }
        if Self.v2CoreAdditions.contains(self) { return .coreExtension }
        if Self.richContentAdditions.contains(self) { return .richContent }
        return .optional
    }

    public static let f3b1Activated: [Self] = [.strikethrough, .inlineCode, .thematicBreak]
    public static let f3b2WebKitActivated: [Self] = [.taskListItem, .checkedMarker, .uncheckedMarker]
    public static let tableRoles: [Self] = [.table, .tableHeaderRow, .tableBodyRow, .tableHeader, .tableBodyCell]

    /// Candidate activation, independent of the saved profile's role set.
    /// Callers must also check profile membership before editing or emission.
    public var isEditableInCurrentProfile: Bool {
        coverageTier == .existing || Self.f3b1Activated.contains(self) ||
            Self.f3b2WebKitActivated.contains(self) || Self.tableRoles.contains(self)
    }
    public var title: String {
        switch self {
        case .paper: "Document Paper"
        case .body: "Base Typography"
        case .h1: "Heading 1"
        case .h2: "Heading 2"
        case .h3: "Heading 3"
        case .h4: "Heading 4"
        case .h5: "Heading 5"
        case .h6: "Heading 6"
        case .link: "Link"
        case .quote: "Blockquote"
        case .code: "Code Block"
        case .tableHeader: "Table Header Cell"
        case .paragraph: "Paragraph"
        case .strong: "Strong"
        case .emphasis: "Emphasis"
        case .unorderedList: "Unordered List"
        case .orderedList: "Ordered List"
        case .listItem: "List Item"
        case .unorderedMarker: "Unordered List Marker"
        case .orderedMarker: "Ordered List Marker"
        case .strikethrough: "Strikethrough"
        case .inlineCode: "Inline Code"
        case .thematicBreak: "Thematic Break"
        case .taskListItem: "Task List Item"
        case .checkedMarker: "Checked Marker"
        case .uncheckedMarker: "Unchecked Marker"
        case .table: "Table Container"
        case .tableHeaderRow: "Header Row"
        case .tableBodyRow: "Body Row"
        case .tableBodyCell: "Table Body Cell"
        case .image: "Image"
        case .inlineMath: "Inline Math"
        case .displayMath: "Display Math"
        case .diagram: "Diagram"
        case .rendererDiagnostic: "Renderer Diagnostic"
        case .unsupportedContent: "Unsupported Content Placeholder"
        case .footnote: "Footnote"
        case .footnoteReference: "Footnote Reference"
        }
    }

    public var introducedInStudioV3: Bool {
        switch self {
        case .paragraph, .strong, .emphasis, .unorderedList, .orderedList,
             .listItem, .unorderedMarker, .orderedMarker: true
        default: false
        }
    }
    public var permitsSurface: Bool {
        [.quote, .code, .tableHeader, .inlineCode, .checkedMarker, .uncheckedMarker,
         .table, .tableHeaderRow, .tableBodyRow, .tableBodyCell, .image, .displayMath,
         .diagram, .rendererDiagnostic, .unsupportedContent, .footnote].contains(self)
    }
    public var isHeading: Bool { [.h1, .h2, .h3, .h4, .h5, .h6].contains(self) }
    public var isMarker: Bool { self == .unorderedMarker || self == .orderedMarker }
    public var isList: Bool { self == .unorderedList || self == .orderedList }

    /// One registry shared by admission, resolution and the future editor.
    public var properties: Set<DocumentStyleProperty> {
        // Proposed typed property vocabulary for reserved slots. No new
        // property is editable until the corresponding projector is admitted.
        if coverageTier != .existing {
            let text: Set<DocumentStyleProperty> = [.font, .foreground, .size, .weight, .slant]
            switch self {
            case .strikethrough, .footnoteReference: return text
            case .inlineCode: return text.union([.surface])
            case .thematicBreak: return [.foreground, .before, .after]
            case .taskListItem: return text.union([.alignment, .leading, .itemSpacing])
            case .checkedMarker, .uncheckedMarker: return [.foreground, .size, .surface]
            case .table: return [.measure, .before, .after, .surface]
            case .tableHeaderRow, .tableBodyRow: return [.foreground, .surface]
            case .tableBodyCell: return text.union([.surface])
            case .image, .diagram: return [.measure, .alignment, .before, .after, .surface]
            case .inlineMath: return [.size, .foreground]
            case .displayMath: return [.size, .foreground, .alignment, .before, .after, .surface]
            case .rendererDiagnostic, .unsupportedContent, .footnote:
                return text.union([.leading, .before, .after, .surface])
            default: return []
            }
        }
        if self == .paper { return [.foreground] }
        if isList { return [.indent, .before, .after, .markerPosition] }
        if isMarker { return [.font, .foreground, .size, .weight, .markerKind] }
        var p: Set<DocumentStyleProperty> = [.font, .foreground, .size, .weight, .slant]
        if self == .body { p.formUnion([.leading, .measure]) }
        if self == .paragraph { p.formUnion([.alignment, .firstLineIndent, .before, .after, .leading]) }
        if isHeading || self == .quote { p.formUnion([.before, .after, .leading]) }
        if self == .listItem { p.formUnion([.alignment, .leading, .itemSpacing]) }
        if [.strong, .emphasis, .link].contains(self) { p.insert(.decoration) }
        if permitsSurface { p.insert(.surface) }
        return p
    }
}

public enum DocumentStyleProperty: String, CaseIterable, Codable, Hashable, Sendable {
    case font, foreground, size, surface, weight, slant, decoration
    case leading, measure, alignment, firstLineIndent, before, after
    case indent, itemSpacing, markerPosition, markerKind
}

public enum StyleFontWeight: String, CaseIterable, Codable, Sendable {
    case normal, medium, semibold, bold, bolder
}
public enum StyleFontSlant: String, CaseIterable, Codable, Sendable {
    case normal, italic
}
public enum StyleTextDecoration: String, CaseIterable, Codable, Sendable {
    case none, underline
}
public enum StyleAlignment: String, CaseIterable, Codable, Sendable {
    case start, center, end, justify
}
public enum StyleMarkerPosition: String, CaseIterable, Codable, Sendable {
    case outside, inside
}
public enum StyleMarkerKind: String, CaseIterable, Codable, Sendable {
    case disc, circle, square, decimal
    case decimalLeadingZero = "decimal-leading-zero"
    case lowerAlpha = "lower-alpha"
    case upperAlpha = "upper-alpha"
    case lowerRoman = "lower-roman"
    case upperRoman = "upper-roman"

    public func isAllowed(for role: DocumentStyleRole) -> Bool {
        switch self {
        case .disc, .circle, .square: role == .unorderedMarker
        default: role == .orderedMarker
        }
    }
}

/// nil = profile/context default; explicit normal/none remains an override.
public struct SemanticTextOverrides: Codable, Equatable, Sendable {
    public var weight: StyleFontWeight?
    public var slant: StyleFontSlant?
    public var decoration: StyleTextDecoration?
    public init(weight: StyleFontWeight? = nil, slant: StyleFontSlant? = nil,
                decoration: StyleTextDecoration? = nil) {
        self.weight = weight; self.slant = slant; self.decoration = decoration
    }
    public var properties: Set<DocumentStyleProperty> {
        var p = Set<DocumentStyleProperty>()
        if weight != nil { p.insert(.weight) }
        if slant != nil { p.insert(.slant) }
        if decoration != nil { p.insert(.decoration) }
        return p
    }
}

public enum StyleSpacingBinding: Codable, Equatable, Sendable {
    case zero
    case token(String)
}
public struct SemanticLayoutBindings: Codable, Equatable, Sendable {
    public var leadingRef: String?
    public var measureRef: String?
    public var alignment: StyleAlignment?
    public var firstLineIndent: StyleSpacingBinding?
    public var before: StyleSpacingBinding?
    public var after: StyleSpacingBinding?
    public var indent: StyleSpacingBinding?
    public var itemSpacing: StyleSpacingBinding?
    public var markerPosition: StyleMarkerPosition?

    public init(leadingRef: String? = nil, measureRef: String? = nil,
                alignment: StyleAlignment? = nil, firstLineIndent: StyleSpacingBinding? = nil,
                before: StyleSpacingBinding? = nil, after: StyleSpacingBinding? = nil,
                indent: StyleSpacingBinding? = nil, itemSpacing: StyleSpacingBinding? = nil,
                markerPosition: StyleMarkerPosition? = nil) {
        self.leadingRef = leadingRef; self.measureRef = measureRef
        self.alignment = alignment; self.firstLineIndent = firstLineIndent
        self.before = before; self.after = after; self.indent = indent
        self.itemSpacing = itemSpacing; self.markerPosition = markerPosition
    }
    public var properties: Set<DocumentStyleProperty> {
        var p = Set<DocumentStyleProperty>()
        if leadingRef != nil { p.insert(.leading) }
        if measureRef != nil { p.insert(.measure) }
        if alignment != nil { p.insert(.alignment) }
        if firstLineIndent != nil { p.insert(.firstLineIndent) }
        if before != nil { p.insert(.before) }
        if after != nil { p.insert(.after) }
        if indent != nil { p.insert(.indent) }
        if itemSpacing != nil { p.insert(.itemSpacing) }
        if markerPosition != nil { p.insert(.markerPosition) }
        return p
    }
}

public enum SemanticCoverageTier: String, Sendable, Encodable {
    case existing, coreExtension, richContent, optional
}

public enum ThemeRoleProfile: String, Sendable, Encodable {
    case markdownV1 = "view-markdown/markdown-roles-v1"
    case markdownV2 = "view-markdown/markdown-roles-v2-core"

    public var roles: [DocumentStyleRole] {
        switch self {
        case .markdownV1: DocumentStyleRole.v1Roles
        case .markdownV2: DocumentStyleRole.v1Roles + DocumentStyleRole.v2CoreAdditions
        }
    }

    public var editableRoles: [DocumentStyleRole] {
        roles.filter(\.isEditableInCurrentProfile)
    }
}

public enum SemanticStyleBackend: String, CaseIterable, Sendable {
    case webKit, typst
}

/// Static implementation inventory, never a native fidelity certificate.
public enum SemanticPropertyCapability: String, Sendable {
    case implementedCandidate, pending, restricted, notApplicable
}

public enum SemanticCoverageProfile {
    public static let core = ThemeRoleProfile.markdownV2.roles
    public static let richContent = core + DocumentStyleRole.richContentAdditions
    public static let catalog = richContent + DocumentStyleRole.optionalAdditions

    public static func capability(role: DocumentStyleRole, property: DocumentStyleProperty,
                                  backend: SemanticStyleBackend,
                                  semanticTaskHooks: Bool = true) -> SemanticPropertyCapability {
        guard role.properties.contains(property) else { return .notApplicable }
        if role == .image || role == .diagram || role == .inlineMath ||
            role == .footnote || role == .footnoteReference {
            // Asset/extension admission or contextual math recognition
            // remains restricted, irrespective of the proposed style.
            return .restricted
        }
        guard role.isEditableInCurrentProfile else { return .pending }
        if backend == .webKit { return .implementedCandidate }
        if DocumentStyleRole.tableRoles.contains(role) { return .implementedCandidate }
        // F3B.2 ordinary lists use native list/enum, not fabricated counters.
        // Released SwiftMD 1.3.0 supports task properties by default.
        // Explicit false describes an input without the typed task transfer.
        if DocumentStyleRole.f3b2WebKitActivated.contains(role) {
            guard semanticTaskHooks else { return .pending }
            if role == .taskListItem {
                return [.font, .foreground, .size, .weight, .slant].contains(property)
                    ? .implementedCandidate : .pending
            }
            return [.foreground, .size, .surface].contains(property) ? .implementedCandidate : .pending
        }
        if role.isList {
            return [.indent, .before, .after].contains(property) ? .implementedCandidate : .pending
        }
        if role.isMarker {
            return .implementedCandidate
        }
        if role == .listItem {
            return [.font, .foreground, .size, .weight, .slant, .itemSpacing].contains(property)
                ? .implementedCandidate : .pending
        }
        // Other geometry, exact fonts and tagged/nested fidelity remain open.
        if role == .paper { return property == .foreground ? .implementedCandidate : .notApplicable }
        if role == .thematicBreak { return .implementedCandidate }
        if [.inlineCode, .code, .quote].contains(role) && property == .surface {
            // Solid fills only; gradient and effects are disclosed separately.
            return .implementedCandidate
        }
        if role == .body || role.isHeading ||
            [.paragraph, .strong, .emphasis, .link, .strikethrough, .inlineCode, .quote, .code].contains(role),
           [.font, .foreground, .size, .weight, .slant, .decoration].contains(property) {
            return .implementedCandidate
        }
        return .pending
    }
}

/// Renderer values have no live token references, store or arbitrary CSS.
public struct ResolvedThemeColor: Equatable, Sendable, Encodable {
    public let rgb: UInt32
    public init?(hex: String) {
        guard hex.utf8.count == 7, hex.first == "#",
              hex.utf8.dropFirst().allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }),
              let value = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        rgb = value
    }
    public var hex: String { String(format: "#%06X", rgb) }
}
public enum ResolvedLengthUnit: String, Sendable, Encodable { case px, rem }
public struct ResolvedLength: Equatable, Sendable, Encodable {
    public let value: Double
    public let unit: ResolvedLengthUnit
    public init?(value: Double, unit: ResolvedLengthUnit) {
        guard value.isFinite, value >= 0, value <= (unit == .px ? 2000 : 125) else { return nil }
        self.value = value == 0 ? 0 : value; self.unit = unit
    }
}
public struct ResolvedLeading: Equatable, Sendable, Encodable {
    public let ratio: Double
    public init?(ratio: Double) {
        guard ratio.isFinite, (0.8...3).contains(ratio) else { return nil }
        self.ratio = ratio
    }
}
public enum ResolvedThemeFont: String, Sendable, Encodable {
    case georgia, helveticaNeue, menlo, avenirNext, timesNewRoman, arial
    case systemSans, serif, sansSerif, monospace

    public var displayName: String {
        switch self {
        case .georgia: "Georgia"
        case .helveticaNeue: "Helvetica Neue"
        case .menlo: "Menlo"
        case .avenirNext: "Avenir Next"
        case .timesNewRoman: "Times New Roman"
        case .arial: "Arial"
        case .systemSans: "System Sans"
        case .serif: "Generic Serif"
        case .sansSerif: "Generic Sans Serif"
        case .monospace: "Generic Monospace"
        }
    }
}
public enum ResolvedThemeSurface: Equatable, Sendable, Encodable {
    case solid(ResolvedThemeColor)
    // Native Studio 0 degrees points left to right; target conversion is TB01B.
    case linearTwoStop(ResolvedThemeColor, ResolvedThemeColor, degrees: Double)
}
public enum ResolvedThemeColorMode: String, Sendable, Encodable { case light, dark }
public enum ThemeProjectionIssue: String, Sendable, Encodable {
    case fontFallback, unsupportedSurface, surfaceEffectsOmitted, legacyPropertyOmitted
    case lowContrast, emphasisNotDistinct
}
public struct ThemeProjectionDiagnostic: Equatable, Sendable, Encodable {
    public let issue: ThemeProjectionIssue
    public let role: DocumentStyleRole
    public let mode: ResolvedThemeColorMode
    public let detail: String
    public init(_ issue: ThemeProjectionIssue, role: DocumentStyleRole, mode: ResolvedThemeColorMode, detail: String) {
        self.issue = issue; self.role = role; self.mode = mode; self.detail = detail
    }
}
public struct ThemeRevisionIdentity: Equatable, Sendable, Encodable {
    public let id: UUID
    public let revision: Int
    public let name: String
    public init(id: UUID, revision: Int, name: String) {
        self.id = id; self.revision = revision; self.name = name
    }
}
public struct ResolvedRoleLayout: Equatable, Sendable, Encodable {
    public let leading: ResolvedLeading?
    public let alignment: StyleAlignment?
    public let firstLineIndent: ResolvedLength?
    public let before: ResolvedLength?
    public let after: ResolvedLength?
    public let indent: ResolvedLength?
    public let itemSpacing: ResolvedLength?
    public let markerPosition: StyleMarkerPosition?
    public let measure: ResolvedLength?
    public init(leading: ResolvedLeading? = nil, alignment: StyleAlignment? = nil,
                firstLineIndent: ResolvedLength? = nil, before: ResolvedLength? = nil,
                after: ResolvedLength? = nil, indent: ResolvedLength? = nil,
                itemSpacing: ResolvedLength? = nil, markerPosition: StyleMarkerPosition? = nil,
                measure: ResolvedLength? = nil) {
        self.leading = leading; self.alignment = alignment; self.firstLineIndent = firstLineIndent
        self.before = before; self.after = after; self.indent = indent
        self.itemSpacing = itemSpacing; self.markerPosition = markerPosition
        self.measure = measure
    }
}
public struct ResolvedSemanticStyle: Equatable, Sendable, Encodable, Identifiable {
    public let role: DocumentStyleRole
    public var id: DocumentStyleRole { role }
    // nil here is contextual inheritance, not an unresolved token or lookup.
    public let font: ResolvedThemeFont?
    public let foreground: ResolvedThemeColor?
    public let size: ResolvedLength?
    public let surface: ResolvedThemeSurface?
    public let text: SemanticTextOverrides
    public let layout: ResolvedRoleLayout
    public let marker: StyleMarkerKind?
    public init(role: DocumentStyleRole, font: ResolvedThemeFont? = nil,
                foreground: ResolvedThemeColor? = nil, size: ResolvedLength? = nil,
                surface: ResolvedThemeSurface? = nil, text: SemanticTextOverrides = .init(),
                layout: ResolvedRoleLayout = .init(), marker: StyleMarkerKind? = nil) {
        self.role = role; self.font = font; self.foreground = foreground; self.size = size
        self.surface = surface; self.text = text; self.layout = layout; self.marker = marker
    }
}
public struct ResolvedReadingLayout: Equatable, Sendable, Encodable {
    public let leading: ResolvedLeading
    public let measure: ResolvedLength
    public let paragraphSpacing: ResolvedLength
    public init(leading: ResolvedLeading, measure: ResolvedLength, paragraphSpacing: ResolvedLength) {
        self.leading = leading; self.measure = measure; self.paragraphSpacing = paragraphSpacing
    }
}
public struct ResolvedThemeMode: Equatable, Sendable, Encodable {
    public let mode: ResolvedThemeColorMode
    public let paper: ResolvedThemeColor
    public let ink: ResolvedThemeColor
    public let accent: ResolvedThemeColor
    public let muted: ResolvedThemeColor
    public let rule: ResolvedThemeColor
    public let code: ResolvedThemeColor
    public let layout: ResolvedReadingLayout
    public let styles: [ResolvedSemanticStyle]
    public init(mode: ResolvedThemeColorMode, paper: ResolvedThemeColor, ink: ResolvedThemeColor,
                accent: ResolvedThemeColor, muted: ResolvedThemeColor, rule: ResolvedThemeColor,
                code: ResolvedThemeColor, layout: ResolvedReadingLayout, styles: [ResolvedSemanticStyle]) {
        self.mode = mode; self.paper = paper; self.ink = ink; self.accent = accent
        self.muted = muted; self.rule = rule; self.code = code; self.layout = layout; self.styles = styles
    }
    public func style(for role: DocumentStyleRole) -> ResolvedSemanticStyle? {
        styles.first { $0.role == role }
    }
}
public struct ResolvedDocumentTheme: Equatable, Sendable, Encodable {
    public let identity: ThemeRevisionIdentity
    public let profile: ThemeRoleProfile
    public let light: ResolvedThemeMode
    public let dark: ResolvedThemeMode
    public let diagnostics: [ThemeProjectionDiagnostic]
    public init(identity: ThemeRevisionIdentity, profile: ThemeRoleProfile,
                light: ResolvedThemeMode, dark: ResolvedThemeMode, diagnostics: [ThemeProjectionDiagnostic]) {
        self.identity = identity; self.profile = profile; self.light = light; self.dark = dark
        self.diagnostics = diagnostics
    }
    public func mode(_ mode: ResolvedThemeColorMode) -> ResolvedThemeMode {
        mode == .light ? light : dark
    }
}


/// Application-owned presentation baseline for the canonical Markdown profile.
/// These constants express intended semantics; actual engine measurements
/// and backend-specific box geometry remain separate qualification concerns.
public enum MarkdownStyleBaseline {
    public static let rootFontPixels: Double = 16
    public static let baseWeight: StyleFontWeight = .normal
    public static let baseSlant: StyleFontSlant = .normal
    public static let headingLeading = ResolvedLeading(ratio: 1.2)!
    public static let tableCellPaddingBlock: Double = 8
    public static let tableCellPaddingInline: Double = 9.6
    public static let tableRuleWidth: Double = 1

    public static func before(_ role: DocumentStyleRole) -> ResolvedLength? {
        switch role {
        case .h1, .paragraph, .quote, .table: pixels(0)
        case .thematicBreak: pixels(16)
        case .h2: pixels(32)
        case .h3, .h4, .h5, .h6: pixels(24)
        default: nil
        }
    }

    public static func after(_ role: DocumentStyleRole,
                             paragraphSpacing: ResolvedLength) -> ResolvedLength? {
        switch role {
        case .h1: pixels(24)
        case .h2: pixels(9.6)
        case .h3, .h4, .h5, .h6: pixels(12)
        case .paragraph, .quote, .orderedList, .unorderedList, .table: paragraphSpacing
        case .thematicBreak: pixels(16)
        default: nil
        }
    }

    public static func pixels(_ value: Double) -> ResolvedLength? {
        ResolvedLength(value: value, unit: .px)
    }
}
