import Foundation
import ViewMarkdownPublication

/// TH01: versioned, typed theme composition snapshots. A resource is pinned
/// into this theme: its source library may change without changing this revision.
/// This is the native Theme Studio foundation, NOT the full Theme v0.5 DAG or
/// an authorization to project arbitrary CSS/Typst into the Reader.
enum ThemeStudioFailure: Error, LocalizedError, Equatable {
    case invalidIdentity
    case invalidResource(String)
    case duplicateResource(String)
    case invalidColor(String)
    case missingReference(String)
    case cyclicReference(String)
    case invalidRole(String)
    case immutableBuiltin
    case staleRevision
    case unsavedTheme
    case missingCollection

    var errorDescription: String? {
        switch self {
        case .invalidIdentity: "Theme name or description is outside the permitted bounds."
        case .invalidResource(let id): "Invalid or unsupported Theme resource: \(id)."
        case .duplicateResource(let id): "Duplicate Theme resource identifier: \(id)."
        case .invalidColor(let hex): "Expected opaque sRGB #RRGGBB, found: \(hex)."
        case .missingReference(let ref): "Theme reference is missing or has the wrong type: \(ref)."
        case .cyclicReference(let route): "Cyclic resource dependency: \(route)."
        case .invalidRole(let role): "Unsupported or duplicated semantic role: \(role)."
        case .immutableBuiltin: "Built-in Themes cannot be overwritten. Customize a copy."
        case .staleRevision: "This Theme changed since it was opened. Reopen before saving."
        case .unsavedTheme: "Save the Theme before adding it to favorites or collections."
        case .missingCollection: "The selected Theme collection no longer exists."
        }
    }
}

enum ThemeStudioMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case light = "Light"
    case dark = "Dark"
    var id: String { rawValue }
}

enum ThemeStudioOrigin: String, Codable, Sendable {
    case builtin
    case personal
}

/// Advisory provenance only. Never a live link to a library's mutable "latest".
struct ThemeStudioSourcePin: Codable, Equatable, Sendable {
    var library: String
    var assetID: String
    var revision: Int
    var digest: String
}

struct ThemeStudioBasedOn: Codable, Equatable, Sendable {
    var id: UUID
    var revision: Int
}

struct ThemeStudioFont: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var label: String
    var family: String
    var fallback: String
    var pin: ThemeStudioSourcePin? = nil
}

struct ThemeStudioColor: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var label: String
    var light: String
    var dark: String
    /// Whole-token alias only. No free CSS or JSON pointers.
    var alias: String? = nil
    var pin: ThemeStudioSourcePin? = nil
}

struct ThemeStudioSurface: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var label: String
    /// Legacy v1 two-tone specimens remain readable. v2 can pin the
    /// complete native Light/Dark SurfaceAppearance instead.
    var light: String
    var lightSecondary: String
    var dark: String
    var darkSecondary: String
    var pin: ThemeStudioSourcePin? = nil
    var lightAppearance: SurfaceAppearance? = nil
    var darkAppearance: SurfaceAppearance? = nil

    func appearance(for mode: ThemeStudioMode) -> SurfaceAppearance {
        if let imported = mode == .light ? lightAppearance : darkAppearance {
            return imported
        }
        let colors = mode == .light ? [light, lightSecondary] : [dark, darkSecondary]
        return SurfaceAppearance(
            fill: .gradient(.linear, colors),
            textColorHex: mode == .light ? "#193338" : "#EFF3EF"
        )
    }
}

enum ThemeStudioScaleKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case typeSize = "Type Size"
    case spacing = "Spacing"
    case leading = "Leading"
    case measure = "Measure"

    var id: String { rawValue }
    var unit: String {
        switch self {
        case .leading: "unitless"
        case .typeSize, .spacing, .measure: "px"
        }
    }

    var libraryFamily: ScaleFamily {
        switch self {
        case .typeSize: .typeSize
        case .spacing: .spacing
        case .leading: .leading
        case .measure: .measure
        }
    }
}

struct ThemeStudioScale: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var label: String
    var kind: ThemeStudioScaleKind
    var value: Double
    var pin: ThemeStudioSourcePin? = nil
    /// nil preserves the original v1 px / unitless convention.
    var sourceUnit: ScaleUnit? = nil

    var displayUnit: String { sourceUnit?.rawValue ?? kind.unit }
    /// Explicit reference root for native specimens ONLY, not a Reader or
    /// print unit policy. The canonical imported value and unit stay intact.
    var specimenValue: Double { sourceUnit == .rem ? value * 16 : value }
}

// The shared finite role registry is the one authority for both packages.
typealias ThemeStudioRole = DocumentStyleRole

struct ThemeStudioStyle: Codable, Equatable, Sendable, Identifiable {
    var role: ThemeStudioRole
    var fontRef: String? = nil
    var foregroundRef: String? = nil
    var sizeRef: String? = nil
    var surfaceRef: String? = nil
    // Optional v3 fields: absence decodes all previous saved records.
    var text: SemanticTextOverrides? = nil
    var layout: SemanticLayoutBindings? = nil
    var marker: StyleMarkerKind? = nil

    var id: String { role.rawValue }

    var requiresV3: Bool { role.introducedInStudioV3 || text != nil || layout != nil || marker != nil }
    var explicitProperties: Set<DocumentStyleProperty> {
        var p = text?.properties ?? []
        p.formUnion(layout?.properties ?? [])
        if fontRef != nil { p.insert(.font) }
        if foregroundRef != nil { p.insert(.foreground) }
        if sizeRef != nil { p.insert(.size) }
        if surfaceRef != nil { p.insert(.surface) }
        if marker != nil { p.insert(.markerKind) }
        return p
    }
}

struct ThemeStudioDefinition: Codable, Equatable, Sendable, Identifiable {
    /// Studio profile v1 is legacy TH01; v2 adds pinned full Surface
    /// appearances and explicit Scale Library units; v3 adds semantic role
    /// overrides; v4 adds the complete 31-slot Coverage v2 Core envelope.
    /// No read-time migration or DTCG interchange.
    var formatVersion: Int = 1
    var id: UUID
    var revision: Int
    var origin: ThemeStudioOrigin
    var name: String
    var summary: String
    var category: String
    var basedOn: ThemeStudioBasedOn? = nil
    var fonts: [ThemeStudioFont]
    var colors: [ThemeStudioColor]
    var surfaces: [ThemeStudioSurface]
    var scales: [ThemeStudioScale]
    var styles: [ThemeStudioStyle]

    var isBuiltin: Bool { origin == .builtin }
    var roleProfile: ThemeRoleProfile { formatVersion >= 4 ? .markdownV2 : .markdownV1 }
    var resourceCount: Int {
        fonts.count + colors.count + surfaces.count + scales.count
    }

    func style(for role: ThemeStudioRole) -> ThemeStudioStyle? {
        styles.first(where: { $0.role == role })
    }

    /// Aliases are resolved strictly within the *same* saved Theme snapshot.
    func color(_ id: String, mode: ThemeStudioMode) -> String? {
        var index: [String: ThemeStudioColor] = [:]
        for token in colors { index[token.id] = token }
        // Invalid drafts with duplicate IDs must not trap during a preview.
        // The canonical validator separately rejects every duplicate.
        var visited = Set<String>()
        var current = id
        while let token = index[current] {
            guard visited.insert(current).inserted else { return nil }
            if let alias = token.alias {
                current = alias
            } else {
                return mode == .light ? token.light : token.dark
            }
        }
        return nil
    }

    func validated() throws -> Self {
        let name = self.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...4).contains(formatVersion), revision >= 0,
              (1...100).contains(name.count),
              summary.count <= 600, category.count <= 60,
              (1...12).contains(fonts.count),
              (2...32).contains(colors.count),
              (1...24).contains(surfaces.count),
              (4...48).contains(scales.count),
              (1...32).contains(styles.count) else {
            throw ThemeStudioFailure.invalidIdentity
        }

        var seen = Set<String>()
        func register(_ id: String, prefix: String) throws {
            guard id.hasPrefix(prefix), id.count <= 85,
                  id.unicodeScalars.allSatisfy({
                      CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-/.")
                          .contains($0)
                  }) else {
                throw ThemeStudioFailure.invalidResource(id)
            }
            guard seen.insert(id).inserted else {
                throw ThemeStudioFailure.duplicateResource(id)
            }
        }

        func validatePin(
            _ pin: ThemeStudioSourcePin?, id: String, library: String
        ) throws {
            guard let pin else { return }
            guard pin.library == library, pin.revision >= 1,
                  !pin.assetID.isEmpty, pin.assetID.count <= 160,
                  pin.digest.count == 64,
                  pin.digest.unicodeScalars.allSatisfy({
                      CharacterSet(charactersIn: "0123456789abcdef")
                          .contains($0)
                  }) else {
                throw ThemeStudioFailure.invalidResource(id)
            }
        }
        if let basedOn, basedOn.id == id {
            throw ThemeStudioFailure.invalidIdentity
        }
        for font in fonts {
            try register(font.id, prefix: "font/")
            try validatePin(font.pin, id: font.id, library: "FontStudio")
            guard !font.family.isEmpty, font.family.count <= 100,
                  !font.label.isEmpty, font.label.count <= 60,
                  !font.fallback.isEmpty, font.fallback.count <= 100 else {
                throw ThemeStudioFailure.invalidResource(font.id)
            }
        }
        for color in colors {
            try register(color.id, prefix: "color/")
            try validatePin(color.pin, id: color.id, library: "ColorStudio")
            guard !color.label.isEmpty else {
                throw ThemeStudioFailure.invalidResource(color.id)
            }
            if color.alias == nil {
                _ = try ThemeStudioHex.normalized(color.light)
                _ = try ThemeStudioHex.normalized(color.dark)
            } else if !color.light.isEmpty || !color.dark.isEmpty || color.pin != nil {
                throw ThemeStudioFailure.invalidResource(color.id)
            }
        }
        for surface in surfaces {
            try register(surface.id, prefix: "surface/")
            try validatePin(surface.pin, id: surface.id, library: "SurfaceStudio")
            _ = try ThemeStudioHex.normalized(surface.light)
            _ = try ThemeStudioHex.normalized(surface.lightSecondary)
            _ = try ThemeStudioHex.normalized(surface.dark)
            _ = try ThemeStudioHex.normalized(surface.darkSecondary)
            switch (surface.lightAppearance, surface.darkAppearance) {
            case (nil, nil): break
            case let (light?, dark?):
                guard formatVersion >= 2,
                      surface.pin?.library == "SurfaceStudio" else {
                    throw ThemeStudioFailure.invalidResource(surface.id)
                }
                _ = try light.validated()
                _ = try dark.validated()
            default:
                throw ThemeStudioFailure.invalidResource(surface.id)
            }
        }
        for scale in scales {
            try register(scale.id, prefix: "scale/")
            try validatePin(scale.pin, id: scale.id, library: "ScaleLibrary")
            guard scale.value.isFinite, (0.1...2000).contains(scale.value),
                  !scale.label.isEmpty else {
                throw ThemeStudioFailure.invalidResource(scale.id)
            }
            if let unit = scale.sourceUnit {
                guard formatVersion >= 2,
                      scale.kind.libraryFamily.accepts(scale.value, unit: unit) else {
                    throw ThemeStudioFailure.invalidResource(scale.id)
                }
            } else if scale.kind == .leading,
                      !(0.8...3.0).contains(scale.value) {
                throw ThemeStudioFailure.invalidResource(scale.id)
            }
        }

        let colorIndex = Dictionary(uniqueKeysWithValues: colors.map { ($0.id, $0) })
        var permanent = Set<String>()
        var active = [String]()
        func visit(_ id: String) throws {
            if permanent.contains(id) { return }
            guard let token = colorIndex[id] else {
                throw ThemeStudioFailure.missingReference(id)
            }
            if active.contains(id) {
                throw ThemeStudioFailure.cyclicReference(
                    (active + [id]).joined(separator: " → ")
                )
            }
            active.append(id)
            if let next = token.alias { try visit(next) }
            active.removeLast()
            permanent.insert(id)
        }
        for token in colors { try visit(token.id) }

        let fontIDs = Set(fonts.map(\.id))
        let colorIDs = Set(colors.map(\.id))
        let scaleMap = Dictionary(uniqueKeysWithValues: scales.map { ($0.id, $0) })
        let surfaceIDs = Set(surfaces.map(\.id))
        var roles = Set<ThemeStudioRole>()
        for style in styles {
            guard roles.insert(style.role).inserted else {
                throw ThemeStudioFailure.invalidRole(style.role.id)
            }
            guard roleProfile.roles.contains(style.role) else {
                throw ThemeStudioFailure.invalidRole(style.role.id)
            }
            if !style.role.isEditableInCurrentProfile {
                // Core v2 reserved slots have no live renderer binding yet.
                guard style.explicitProperties.isEmpty else {
                    throw ThemeStudioFailure.invalidRole(style.role.id)
                }
            }
            if style.requiresV3 && formatVersion < 3 {
                throw ThemeStudioFailure.invalidRole(style.role.id)
            }
            // Legacy records had a broader field envelope. Preserve their
            // readable bytes; v3 admits only registry-approved properties.
            if formatVersion >= 3 {
                guard style.explicitProperties.isSubset(of: style.role.properties),
                      style.marker.map({ $0.isAllowed(for: style.role) }) ?? true else {
                    throw ThemeStudioFailure.invalidRole(style.role.id)
                }
            }
            if let layout = style.layout {
                func check(_ ref: String?, kind: ThemeStudioScaleKind) throws {
                    if let ref, scaleMap[ref]?.kind != kind {
                        throw ThemeStudioFailure.missingReference(ref)
                    }
                }
                try check(layout.leadingRef, kind: .leading)
                try check(layout.measureRef, kind: .measure)
                for binding in [layout.firstLineIndent, layout.before, layout.after,
                                layout.indent, layout.itemSpacing] {
                    if case .token(let ref)? = binding {
                        try check(ref, kind: .spacing)
                    }
                }
            }
            if let value = style.fontRef, !fontIDs.contains(value) {
                throw ThemeStudioFailure.missingReference(value)
            }
            if let value = style.foregroundRef, !colorIDs.contains(value) {
                throw ThemeStudioFailure.missingReference(value)
            }
            if let value = style.surfaceRef {
                guard style.role.permitsSurface else {
                    throw ThemeStudioFailure.invalidRole(style.role.id)
                }
                guard surfaceIDs.contains(value) else {
                    throw ThemeStudioFailure.missingReference(value)
                }
            }
            if let value = style.sizeRef {
                guard scaleMap[value]?.kind == .typeSize else {
                    throw ThemeStudioFailure.missingReference(value)
                }
            }
        }
        if roleProfile == .markdownV2 && roles != Set(roleProfile.roles) {
            throw ThemeStudioFailure.invalidRole("Coverage v2 requires all 31 Core role records")
        }
        guard roles.contains(.paper), roles.contains(.body),
              roles.contains(.h2),
              colorIDs.contains("color/paper"),
              colorIDs.contains("color/ink") else {
            throw ThemeStudioFailure.missingReference("required: paper/body/heading.2")
        }
        guard style(for: .paper)?.foregroundRef == "color/paper",
              style(for: .body)?.fontRef != nil,
              style(for: .body)?.foregroundRef != nil else {
            throw ThemeStudioFailure.invalidRole("required style bindings")
        }
        for mode in ThemeStudioMode.allCases {
            guard color("color/paper", mode: mode) != nil,
                  color("color/ink", mode: mode) != nil else {
                throw ThemeStudioFailure.missingReference("paper/ink mode")
            }
        }

        var normalized = self
        normalized.name = name
        normalized.colors = try colors.map { token in
            var token = token
            if token.alias == nil {
                token.light = try ThemeStudioHex.normalized(token.light)
                token.dark = try ThemeStudioHex.normalized(token.dark)
            }
            return token
        }
        return normalized
    }

    /// Explicit value-only migration. No database writes; source identity,
    /// revision, resource pins, and all old bindings are retained. A legacy
    /// binding that cannot be admitted to v4 is rejected, not dropped.
    func upgradedCoverageV2() throws -> Self {
        let source = try validated()
        if source.roleProfile == .markdownV2 { return source }
        var next = source
        next.formatVersion = 4
        next.styles = ThemeRoleProfile.markdownV2.roles.map {
            source.style(for: $0) ?? ThemeStudioStyle(role: $0)
        }
        return try next.validated()
    }

    func customizedCopy() -> Self {
        var result = self
        result.id = UUID()
        result.name = "\(name) Copy"
        result.origin = .personal
        result.revision = 0
        result.basedOn = ThemeStudioBasedOn(id: id, revision: revision)
        return result
    }
}

enum ThemeStudioHex {
    static func normalized(_ text: String) throws -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.utf8.count == 7, value.first == "#",
              value.utf8.dropFirst().allSatisfy({
                  (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
              }),
              let rgb = UInt32(value.dropFirst(), radix: 16) else {
            throw ThemeStudioFailure.invalidColor(value)
        }
        return String(format: "#%06X", rgb)
    }

    static func contrast(_ foreground: String, _ background: String) -> Double? {
        guard let fg = try? normalized(foreground),
              let bg = try? normalized(background) else { return nil }
        func luminance(_ color: String) -> Double {
            let value = UInt32(color.dropFirst(), radix: 16) ?? 0
            let components = [
                Double((value >> 16) & 0xFF) / 255,
                Double((value >> 8) & 0xFF) / 255,
                Double(value & 0xFF) / 255
            ]
            let linear = components.map { c in
                c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return linear[0] * 0.2126 + linear[1] * 0.7152
                + linear[2] * 0.0722
        }
        let a = luminance(fg)
        let b = luminance(bg)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}

/// Shipped visual/provenance fixtures; every ID is deterministic and each
/// resource count/status shown in the UI comes from *actual* definition data.
enum ThemeStudioBuiltins {
    static let all: [ThemeStudioDefinition] = legacy + [defaultStyle, coverageDefault]

    // The original six definitions remain byte-identical. The default is an
    // ordinary built-in revision visible to Studio, Reader and repository.
    static let defaultStyle: ThemeStudioDefinition = {
        var theme = legacy[1]
        theme.id = UUID(uuidString: "00000000-0000-4000-8000-000000000107")!
        theme.name = "View Markdown Default"
        theme.summary = "Application-owned Markdown style; explicit 20-role profile."
        theme.formatVersion = 3
        theme.styles = DocumentStyleRole.v1Roles.map { role in
            var style = theme.style(for: role) ?? ThemeStudioStyle(role: role)
            if role == .body {
                style.text = .init(weight: .normal, slant: .normal)
                style.layout = .init(leadingRef: "scale/leading", measureRef: "scale/measure")
            }
            return style
        }
        return theme
    }()

    // Distinct immutable identity; the existing Default and six legacy
    // definitions remain unchanged. New Style may opt into Coverage v2.
    static let coverageDefault: ThemeStudioDefinition = {
        var theme = defaultStyle
        theme.id = UUID(uuidString: "00000000-0000-4000-8000-000000000108")!
        theme.name = "View Markdown Default · Coverage v2"
        theme.summary = "31 Core role slots; 30 editable in WebKit."
        theme.basedOn = .init(id: defaultStyle.id, revision: defaultStyle.revision)
        theme.formatVersion = 4
        theme.styles = ThemeRoleProfile.markdownV2.roles.map {
            defaultStyle.style(for: $0) ?? ThemeStudioStyle(role: $0)
        }
        return theme
    }()

    private static let legacy: [ThemeStudioDefinition] = [
        make("00000000-0000-4000-8000-000000000101", "Petrol Research",
             "A refined, research-oriented theme with measured typography, calm surfaces and a distinctive petrol accent.",
             accent: "#17636A", paper: "#F8F7F2", ink: "#193338",
             dark: "#1D3438", darkAccent: "#A1D4CD"),
        make("00000000-0000-4000-8000-000000000102", "Editorial Classic",
             "Quiet, elegant book typography with warm white paper.",
             accent: "#75634D", paper: "#FAF8F3", ink: "#30302C",
             dark: "#292824", darkAccent: "#D7BE9B"),
        make("00000000-0000-4000-8000-000000000103", "Sage Modern",
             "Organic green accents and softly structured editorial layouts.",
             accent: "#507D6D", paper: "#F7F8F2", ink: "#29453D",
             dark: "#253D36", darkAccent: "#B2D1B9"),
        make("00000000-0000-4000-8000-000000000104", "Graphite Study",
             "High-focus technical reading with restrained neutral contrast.",
             accent: "#455966", paper: "#F3F4F4", ink: "#212A30",
             dark: "#1B252B", darkAccent: "#BEC9D0"),
        make("00000000-0000-4000-8000-000000000105", "Linen Editorial",
             "Warm, book-like pages with a muted copper highlight.",
             accent: "#89654A", paper: "#FBF6EC", ink: "#49382F",
             dark: "#352C28", darkAccent: "#D9BBA2"),
        make("00000000-0000-4000-8000-000000000106", "Ocean Notes",
             "Cool blue-green accents for contemporary study notes.",
             accent: "#28778A", paper: "#F1F8F9", ink: "#183840",
             dark: "#193B48", darkAccent: "#9CD7E0")
    ]

    private static func make(
        _ uuid: String, _ name: String, _ summary: String,
        accent: String, paper: String, ink: String,
        dark: String, darkAccent: String
    ) -> ThemeStudioDefinition {
        let white = "#EFF3EF"
        return ThemeStudioDefinition(
            id: UUID(uuidString: uuid)!,
            revision: 1, origin: .builtin,
            name: name, summary: summary, category: "Editorial",
            fonts: [
                .init(id: "font/body", label: "Body Serif",
                      family: "Georgia", fallback: "serif"),
                .init(id: "font/display", label: "Display Sans",
                      family: "Helvetica Neue", fallback: "sans-serif"),
                .init(id: "font/code", label: "Code Mono",
                      family: "Menlo", fallback: "monospace")
            ],
            colors: [
                .init(id: "color/paper", label: "Paper",
                      light: paper, dark: dark),
                .init(id: "color/ink", label: "Ink",
                      light: ink, dark: white),
                .init(id: "color/accent", label: "Accent",
                      light: accent, dark: darkAccent),
                .init(id: "color/muted", label: "Muted Ink",
                      light: "#536B6A", dark: "#B8D0CA"),
                .init(id: "color/rule", label: "Rule",
                      light: "#B1CEC6", dark: "#54756F"),
                .init(id: "color/code", label: "Code Background",
                      light: "#E7F0EA", dark: "#263D3E"),
                .init(id: "color/heading", label: "Heading",
                      light: "", dark: "", alias: "color/accent"),
                .init(id: "color/link", label: "Link",
                      light: "", dark: "", alias: "color/accent")
            ],
            surfaces: [
                .init(id: "surface/paper", label: "Quiet Paper",
                      light: paper, lightSecondary: "#E6EFE8",
                      dark: dark, darkSecondary: "#2E5B59"),
                .init(id: "surface/sage", label: "Sage Wash",
                      light: "#E3EDE6", lightSecondary: "#B5D4C6",
                      dark: "#214D4A", darkSecondary: "#467F78"),
                .init(id: "surface/code", label: "Code Panel",
                      light: "#E7F0EA", lightSecondary: "#D2E2DA",
                      dark: "#263D3E", darkSecondary: "#395C5A"),
                .init(id: "surface/quote", label: "Quiet Quote",
                      light: "#F0F5EB", lightSecondary: "#D7E6DD",
                      dark: "#29484A", darkSecondary: "#3D6961"),
                .init(id: "surface/table", label: "Table Header",
                      light: "#DFECE6", lightSecondary: "#BDDBD0",
                      dark: "#2C5050", darkSecondary: "#477B71")
            ],
            scales: [
                .init(id: "scale/body", label: "Body Medium",
                      kind: .typeSize, value: 17),
                .init(id: "scale/heading-1", label: "Heading XL",
                      kind: .typeSize, value: 34),
                .init(id: "scale/heading-2", label: "Heading Large",
                      kind: .typeSize, value: 25),
                .init(id: "scale/heading-3", label: "Heading Medium",
                      kind: .typeSize, value: 21),
                .init(id: "scale/spacing-3", label: "Spacing 3",
                      kind: .spacing, value: 16),
                .init(id: "scale/leading", label: "Editorial Leading",
                      kind: .leading, value: 1.5),
                .init(id: "scale/measure", label: "Reading Measure",
                      kind: .measure, value: 720)
            ],
            styles: [
                .init(role: .paper, foregroundRef: "color/paper"),
                .init(role: .body, fontRef: "font/body",
                      foregroundRef: "color/ink", sizeRef: "scale/body"),
                .init(role: .h1, fontRef: "font/display",
                      foregroundRef: "color/heading", sizeRef: "scale/heading-1"),
                .init(role: .h2, fontRef: "font/display",
                      foregroundRef: "color/heading", sizeRef: "scale/heading-2"),
                .init(role: .h3, fontRef: "font/display",
                      foregroundRef: "color/heading", sizeRef: "scale/heading-3"),
                .init(role: .h4, fontRef: "font/display",
                      foregroundRef: "color/ink", sizeRef: "scale/heading-3"),
                .init(role: .h5, fontRef: "font/display",
                      foregroundRef: "color/ink", sizeRef: "scale/heading-3"),
                .init(role: .h6, fontRef: "font/display",
                      foregroundRef: "color/ink", sizeRef: "scale/body"),
                .init(role: .link, foregroundRef: "color/link"),
                .init(role: .quote, foregroundRef: "color/ink",
                      surfaceRef: "surface/quote"),
                .init(role: .code, fontRef: "font/code",
                      foregroundRef: "color/ink", sizeRef: "scale/body",
                      surfaceRef: "surface/code"),
                .init(role: .tableHeader, foregroundRef: "color/ink",
                      surfaceRef: "surface/table")
            ]
        )
    }
}
