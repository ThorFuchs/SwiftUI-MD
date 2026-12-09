import Foundation
import ViewMarkdownPublication

/// The only bridge from validated Studio definitions to renderer values.
/// No SwiftData, AppKit, network, resource-library reads or raw CSS.
enum DocumentThemeResolver {
    static func resolveSaved(_ definition: ThemeStudioDefinition) throws -> ResolvedDocumentTheme {
        guard definition.revision >= 1 else { throw ThemeStudioFailure.unsavedTheme }
        return try resolveWorking(definition)
    }

    /// A new personal working copy keeps revision zero; it is not a saved theme.
    static func resolveWorking(_ definition: ThemeStudioDefinition) throws -> ResolvedDocumentTheme {
        let theme = try definition.validated()
        var diagnostics: [ThemeProjectionDiagnostic] = []
        let light = try resolve(theme, mode: .light, diagnostics: &diagnostics)
        let dark = try resolve(theme, mode: .dark, diagnostics: &diagnostics)
        return ResolvedDocumentTheme(
            identity: .init(id: theme.id, revision: theme.revision, name: theme.name),
            profile: theme.roleProfile, light: light, dark: dark, diagnostics: diagnostics)
    }

    private static func resolve(_ theme: ThemeStudioDefinition, mode: ThemeStudioMode,
                                diagnostics: inout [ThemeProjectionDiagnostic]) throws -> ResolvedThemeMode {
        let target: ResolvedThemeColorMode = mode == .light ? .light : .dark
        let scales = Dictionary(uniqueKeysWithValues: theme.scales.map { ($0.id, $0) })
        let fonts = Dictionary(uniqueKeysWithValues: theme.fonts.map { ($0.id, $0) })
        let surfaces = Dictionary(uniqueKeysWithValues: theme.surfaces.map { ($0.id, $0) })

        func color(_ hex: String) throws -> ResolvedThemeColor {
            guard let value = ResolvedThemeColor(hex: try ThemeStudioHex.normalized(hex)) else {
                throw ThemeStudioFailure.invalidColor(hex)
            }
            return value
        }
        func tokenColor(_ ref: String) throws -> ResolvedThemeColor {
            guard let hex = theme.color(ref, mode: mode) else {
                throw ThemeStudioFailure.missingReference(ref)
            }
            return try color(hex)
        }
        func optionalColor(_ id: String, fallback: ResolvedThemeColor) throws -> ResolvedThemeColor {
            if theme.colors.contains(where: { $0.id == id }) { return try tokenColor(id) }
            return fallback
        }
        func scale(_ ref: String, kind: ThemeStudioScaleKind) throws -> ThemeStudioScale {
            guard let scale = scales[ref], scale.kind == kind else {
                throw ThemeStudioFailure.missingReference(ref)
            }
            let unit = scale.sourceUnit ?? (kind == .leading ? .ratio : .px)
            // Legacy Studio validation accepted wider numeric values. Reader
            // admission is deliberately stricter, never silently clamps.
            guard kind.libraryFamily.accepts(scale.value, unit: unit) else {
                throw ThemeStudioFailure.invalidResource(ref)
            }
            return scale
        }
        func length(_ ref: String, kind: ThemeStudioScaleKind) throws -> ResolvedLength {
            let step = try scale(ref, kind: kind)
            let unit: ResolvedLengthUnit = step.sourceUnit == .rem ? .rem : .px
            guard let value = ResolvedLength(value: step.value, unit: unit) else {
                throw ThemeStudioFailure.invalidResource(ref)
            }
            return value
        }
        func px(_ value: Double) throws -> ResolvedLength {
            guard let result = ResolvedLength(value: value, unit: .px) else {
                throw ThemeStudioFailure.invalidResource("profile length")
            }
            return result
        }
        func spacing(_ binding: StyleSpacingBinding?) throws -> ResolvedLength? {
            switch binding {
            case nil: return nil
            case .zero?: return try px(0)
            case .token(let ref)?: return try length(ref, kind: .spacing)
            }
        }
        func leading(_ ref: String?, fallback: Double) throws -> ResolvedLeading {
            let value: Double
            if let ref { value = try scale(ref, kind: .leading).value }
            else { value = fallback }
            guard let resolved = ResolvedLeading(ratio: value) else {
                throw ThemeStudioFailure.invalidResource(ref ?? "profile leading")
            }
            return resolved
        }
        func conventional(_ id: String) -> String? { scales[id] == nil ? nil : id }

        let paper = try tokenColor("color/paper")
        let ink = try tokenColor("color/ink")
        let accent = try optionalColor("color/accent", fallback: ink)
        let muted = try optionalColor("color/muted", fallback: ink)
        let rule = try optionalColor("color/rule", fallback: muted)
        let code = try optionalColor("color/code", fallback: paper)
        let body = theme.style(for: .body)
        let measureRef = body?.layout?.measureRef ?? conventional("scale/measure")
        let measure = try measureRef.map { try length($0, kind: .measure) } ?? px(720)
        let paragraphSpacing = try conventional("scale/spacing-3").map {
            try length($0, kind: .spacing)
        } ?? px(16)
        let reading = ResolvedReadingLayout(
            leading: try leading(body?.layout?.leadingRef ?? conventional("scale/leading"), fallback: 1.5),
            measure: measure, paragraphSpacing: paragraphSpacing)

        var resolved: [ResolvedSemanticStyle] = []
        for role in theme.roleProfile.roles {
            let source = theme.style(for: role) ?? ThemeStudioStyle(role: role)
            if !role.isEditableInCurrentProfile {
                // Reserved slots are represented explicitly, not resolved
                // into invented or unsupported renderer properties.
                guard source.explicitProperties.isEmpty else {
                    throw ThemeStudioFailure.invalidRole(role.id)
                }
                resolved.append(.init(role: role))
                continue
            }
            let allowed = role.properties
            // Task is a contextual variant of the same list-item element,
            // not a new inheritance family. Absent local fields retain the
            // ordinary item's resolved values; ordinary items are untouched.
            let taskBase = role == .taskListItem ? resolved.first { $0.role == .listItem } : nil
            if !source.explicitProperties.isSubset(of: allowed) {
                // Only legacy records can arrive here. Do not execute or
                // silently reinterpret any historic unsupported property.
                diagnostics.append(.init(.legacyPropertyOmitted, role: role, mode: target,
                    detail: "Legacy property outside Reader role profile."))
            }

            let font: ResolvedThemeFont?
            if allowed.contains(.font), let ref = source.fontRef {
                guard let token = fonts[ref] else { throw ThemeStudioFailure.missingReference(ref) }
                let known: ResolvedThemeFont?
                switch token.family {
                case "Georgia": known = .georgia
                case "Helvetica Neue": known = .helveticaNeue
                case "Menlo": known = .menlo
                case "Avenir Next": known = .avenirNext
                case "Times New Roman": known = .timesNewRoman
                case "Arial": known = .arial
                case "System": known = .systemSans
                default: known = nil
                }
                if let known, token.pin == nil { font = known }
                else {
                    // Even a matching native PostScript name is not proof of
                    // WebKit access to pinned font bytes. No raw family escapes.
                    switch token.fallback {
                    case "serif": font = .serif
                    case "sans-serif": font = .sansSerif
                    case "monospace": font = .monospace
                    default: throw ThemeStudioFailure.invalidResource(ref)
                    }
                    diagnostics.append(.init(.fontFallback, role: role, mode: target,
                        detail: "Font \(token.label) uses its approved fallback; font admission is not qualified."))
                }
            } else if role == .inlineCode { font = .menlo }
            else { font = role == .code ? .monospace : taskBase?.font }

            let foreground: ResolvedThemeColor?
            if allowed.contains(.foreground), let ref = source.foregroundRef {
                foreground = try tokenColor(ref)
            } else if role == .link { foreground = accent }
            else if role == .paper { foreground = paper }
            else if role == .thematicBreak { foreground = rule }
            else if [.checkedMarker, .uncheckedMarker].contains(role) { foreground = ink }
            else { foreground = taskBase?.foreground }

            let size: ResolvedLength?
            if allowed.contains(.size), let ref = source.sizeRef { size = try length(ref, kind: .typeSize) }
            else {
                switch role {
                case .body, .h6: size = try px(17)
                case .inlineCode: size = try px(15)
                case .checkedMarker, .uncheckedMarker: size = try px(16)
                case .h1: size = try px(34)
                case .h2: size = try px(25)
                case .h3, .h4, .h5: size = try px(21)
                default: size = taskBase?.size
                }
            }

            var text = source.text ?? .init()
            if let taskBase {
                text.weight = text.weight ?? taskBase.text.weight
                text.slant = text.slant ?? taskBase.text.slant
            }
            if !allowed.contains(.weight) { text.weight = nil }
            if !allowed.contains(.slant) { text.slant = nil }
            if !allowed.contains(.decoration) { text.decoration = nil }
            if role == .body {
                text.weight = text.weight ?? MarkdownStyleBaseline.baseWeight
                text.slant = text.slant ?? MarkdownStyleBaseline.baseSlant
            }
            if role == .tableHeader && text.weight == nil { text.weight = .bold }
            if role == .strong && text.weight == nil { text.weight = .bolder }
            if role == .emphasis && text.slant == nil { text.slant = .italic }
            if role.isHeading && text.weight == nil { text.weight = .bold }
            if role == .link && text.decoration == nil { text.decoration = .underline }
            if (role == .strong && text.weight == .normal && text.slant != .italic && text.decoration != .underline)
                || (role == .emphasis && text.slant == .normal && text.weight != .bold &&
                    text.weight != .bolder && text.weight != .semibold && text.weight != .medium &&
                    text.decoration != .underline)
                || (role == .link && text.decoration == StyleTextDecoration.none) {
                diagnostics.append(.init(.emphasisNotDistinct, role: role, mode: target,
                    detail: "Visual distinction may be lost; verify contrast and non-color cues."))
            }

            let l = source.layout ?? .init()
            let roleLeading = try l.leadingRef.map { try leading($0, fallback: reading.leading.ratio) }
            let before = try spacing(l.before)
            let after = try spacing(l.after)
            let indent = try spacing(l.indent)
            let itemSpacing = try spacing(l.itemSpacing)
            let tableMeasure = try (role == .table ? l.measureRef : nil).map {
                try length($0, kind: .measure)
            }
            let layout = ResolvedRoleLayout(
                leading: role == .body ? reading.leading : (roleLeading ??
                    (role.isHeading ? MarkdownStyleBaseline.headingLeading : taskBase?.layout.leading)),
                alignment: l.alignment ?? taskBase?.layout.alignment,
                firstLineIndent: try spacing(l.firstLineIndent),
                before: before ?? MarkdownStyleBaseline.before(role),
                // Keep absent list-after contextual so nested lists retain
                // their explicit compact profile. Other block defaults resolve.
                after: after ?? (role.isList ? nil :
                    MarkdownStyleBaseline.after(role, paragraphSpacing: reading.paragraphSpacing)),
                indent: try indent ?? (role.isList ? px(24) : nil),
                itemSpacing: try itemSpacing ?? (role == .listItem ? px(4) : taskBase?.layout.itemSpacing),
                markerPosition: l.markerPosition ?? (role.isList ? .outside : nil),
                measure: tableMeasure)

            let surface: ResolvedThemeSurface?
            if let ref = source.surfaceRef, allowed.contains(.surface) {
                guard let token = surfaces[ref] else { throw ThemeStudioFailure.missingReference(ref) }
                let full = mode == .light ? token.lightAppearance : token.darkAppearance
                if let full {
                    let appearance = try full.validated()
                    if appearance.fill.kind == .solid, let stop = appearance.fill.stops.first {
                        surface = try .solid(color(stop.colorHex))
                    } else if appearance.fill.kind == .linear, appearance.fill.stops.count == 2 {
                        surface = try .linearTwoStop(color(appearance.fill.stops[0].colorHex),
                            color(appearance.fill.stops[1].colorHex), degrees: appearance.fill.angleDegrees)
                    } else {
                        // Use a declared opaque base, not an unproven mesh approximation.
                        surface = .solid([.code, .inlineCode].contains(role) ? code : paper)
                        diagnostics.append(.init(.unsupportedSurface, role: role, mode: target,
                            detail: "Surface fill uses an opaque profile fallback."))
                    }
                    if appearance.border.style != .none || appearance.shadow.enabled ||
                        appearance.cornerRadius != 0 || foreground != nil && appearance.textColorHex != foreground?.hex {
                        diagnostics.append(.init(.surfaceEffectsOmitted, role: role, mode: target,
                            detail: "Native Surface effects or independent surface text color are not projected in this profile."))
                    }
                } else {
                    let first = mode == .light ? token.light : token.dark
                    let second = mode == .light ? token.lightSecondary : token.darkSecondary
                    surface = try .linearTwoStop(color(first), color(second), degrees: 0)
                }
            } else {
                // Fixed semantic profile fills, not renderer-dependent CSS.
                switch role {
                case .code, .inlineCode: surface = .solid(code)
                case .quote, .checkedMarker, .uncheckedMarker: surface = .solid(paper)
                default: surface = nil
                }
            }

            // A conservative diagnostic for opaque, known local backgrounds;
            // not a full WCAG or native layout proof, especially for nested roles.
            // A surface can inherit body ink; evaluate that known base
            // pair rather than silently omitting its contrast diagnostic.
            let checkedForeground: ResolvedThemeColor?
            if let foreground { checkedForeground = foreground }
            else if surface != nil {
                checkedForeground = try body?.foregroundRef.map { try tokenColor($0) } ?? ink
            } else { checkedForeground = nil }
            if role != .paper, role != .thematicBreak, let foreground = checkedForeground {
                let backgrounds: [ResolvedThemeColor]
                switch surface {
                case .solid(let fill)?: backgrounds = [fill]
                case .linearTwoStop(let a, let b, _)?: backgrounds = [a, b]
                case nil: backgrounds = [paper]
                }
                if backgrounds.contains(where: { (ThemeStudioHex.contrast(foreground.hex, $0.hex) ?? 0) < 4.5 }) {
                    diagnostics.append(.init(.lowContrast, role: role, mode: target,
                        detail: "Text/background contrast below 4.5:1 in an evaluated pair."))
                }
            }
            let marker = source.marker ?? (role == .unorderedMarker ? .disc : role == .orderedMarker ? .decimal : nil)
            resolved.append(.init(role: role, font: font, foreground: foreground, size: size,
                                  surface: surface, text: text, layout: layout, marker: marker))
        }
        return ResolvedThemeMode(mode: target, paper: paper, ink: ink, accent: accent, muted: muted,
                                 rule: rule, code: code, layout: reading, styles: resolved)
    }
}


// TB01E1: a pinned, value-semantic window draft. A named saved definition
// is never mutated in storage. Both modes are validated before publication.
typealias ReaderSemanticStyleDraft = SemanticStyleWorkingDraft

struct SemanticStyleWorkingDraft: Equatable, Sendable {
    let base: ThemeStudioDefinition
    private(set) var definition: ThemeStudioDefinition
    private(set) var resolved: ResolvedDocumentTheme

    init(base: ThemeStudioDefinition, working: ThemeStudioDefinition? = nil) throws {
        let validated = try base.validated()
        let current = try (working ?? base).validated()
        guard current.id == validated.id, current.origin == validated.origin,
              current.revision == validated.revision else { throw ThemeStudioFailure.staleRevision }
        self.base = validated
        self.definition = current
        self.resolved = try DocumentThemeResolver.resolveWorking(current)
        _ = try ReaderThemeCSSProjector.projectWorking(resolved, mode: .light)
        _ = try ReaderThemeCSSProjector.projectWorking(resolved, mode: .dark)
    }

    var isModified: Bool { definition != base }

    static var defaultCandidate: ThemeStudioDefinition { ThemeStudioBuiltins.defaultStyle }

    mutating func edit(_ role: DocumentStyleRole,
                       _ change: (inout ThemeStudioStyle) -> Void) throws {
        guard role != .paper, definition.roleProfile.editableRoles.contains(role) else {
            throw ThemeStudioFailure.invalidRole(role.id)
        }
        var candidate = definition
        let index = candidate.styles.firstIndex { $0.role == role }
        let original = index.map { candidate.styles[$0] } ?? ThemeStudioStyle(role: role)
        var next = original
        change(&next)
        guard next.role == role else { throw ThemeStudioFailure.invalidRole(role.id) }
        if next.text?.properties.isEmpty == true { next.text = nil }
        if next.layout?.properties.isEmpty == true { next.layout = nil }
        guard next != original else { return }
        guard next.explicitProperties.isSubset(of: role.properties) else {
            throw ThemeStudioFailure.invalidRole(role.id)
        }
        // Retain untouched legacy records; upgrading a draft that contains
        // invalid v1 properties fails closed instead of silently deleting them.
        if next.requiresV3 { candidate.formatVersion = max(candidate.formatVersion, 3) }
        if candidate.roleProfile == .markdownV1 &&
            next.explicitProperties.isEmpty && base.style(for: role) == nil {
            if let index { candidate.styles.remove(at: index) }
        } else if let index { candidate.styles[index] = next }
        else { candidate.styles.append(next) }
        try admit(candidate)
    }

    mutating func setPaperColor(_ tokenID: String) throws {
        var candidate = definition
        guard let index = candidate.colors.firstIndex(where: { $0.id == "color/paper" }),
              tokenID != "color/paper",
              candidate.colors.contains(where: { $0.id == tokenID }) else {
            throw ThemeStudioFailure.missingReference(tokenID)
        }
        candidate.colors[index].light = ""
        candidate.colors[index].dark = ""
        candidate.colors[index].alias = tokenID
        candidate.colors[index].pin = nil
        try admit(candidate)
    }

    mutating func reset(_ role: DocumentStyleRole) throws {
        guard definition.roleProfile.editableRoles.contains(role) else {
            throw ThemeStudioFailure.invalidRole(role.id)
        }
        var candidate = definition
        if role == .paper {
            guard let index = candidate.colors.firstIndex(where: { $0.id == "color/paper" }),
                  let original = base.colors.first(where: { $0.id == "color/paper" }) else {
                throw ThemeStudioFailure.missingReference("color/paper")
            }
            candidate.colors[index] = original
        } else if let index = candidate.styles.firstIndex(where: { $0.role == role }) {
            if let original = base.style(for: role) { candidate.styles[index] = original }
            else if candidate.roleProfile == .markdownV2 {
                candidate.styles[index] = ThemeStudioStyle(role: role)
            } else { candidate.styles.remove(at: index) }
        }
        try admit(candidate)
    }

    mutating func resetAll() throws { self = try Self(base: base) }

    private mutating func admit(_ candidate: ThemeStudioDefinition,
                                exactResourceTarget: SemanticResourceTarget? = nil) throws {
        let valid = try removingUnusedLocalResources(candidate).validated()
        let next = try DocumentThemeResolver.resolveWorking(valid)
        _ = try ReaderThemeCSSProjector.projectWorking(next, mode: .light)
        _ = try ReaderThemeCSSProjector.projectWorking(next, mode: .dark)
        // Never add silent renderer fallbacks or contrast/semantic warnings.
        // Returning to the explicitly accepted base remains possible.
        let accepted = try DocumentThemeResolver.resolveWorking(base).diagnostics
        let newDiagnostics = next.diagnostics.filter {
            !resolved.diagnostics.contains($0) && !accepted.contains($0)
        }
        guard newDiagnostics.isEmpty else {
            throw ReaderStyleEditFailure.newLimitations(newDiagnostics.map(\.detail).joined(separator: " "))
        }
        if let target = exactResourceTarget {
            if target.property == .surface {
                // A full Studio appearance has its own text color. When the
                // role inherits contextually we cannot prove that color in
                // every nesting context, so do not claim exact admission.
                guard next.light.style(for: target.role)?.foreground != nil,
                      next.dark.style(for: target.role)?.foreground != nil else {
                    throw ReaderStyleEditFailure.resourceUnavailable(
                        "Choose an explicit text color for this role before binding a Studio Surface.")
                }
            }
            let limitations = next.diagnostics.filter { diagnostic in
                diagnostic.role == target.role &&
                    ((target.property == .font && diagnostic.issue == .fontFallback) ||
                     (target.property == .surface &&
                        [.unsupportedSurface, .surfaceEffectsOmitted].contains(diagnostic.issue)))
            }
            guard limitations.isEmpty else {
                throw ReaderStyleEditFailure.newLimitations(limitations.map(\.detail).joined(separator: " "))
            }
        }
        definition = valid
        resolved = next
    }
}

enum ReaderStyleEditFailure: Error, LocalizedError {
    case newLimitations(String)
    case resourceUnavailable(String)
    var errorDescription: String? {
        switch self {
        case .newLimitations(let details): "Edit not applied: " + details
        case .resourceUnavailable(let details): details
        }
    }
}


/// The role/property pair, not a global resource token, is the editing target.
struct SemanticResourceTarget: Identifiable, Equatable, Sendable {
    let role: DocumentStyleRole
    let property: DocumentStyleProperty

    var id: String { role.rawValue + "/" + property.rawValue }
    var scaleKind: ThemeStudioScaleKind? {
        switch property {
        case .size: .typeSize
        case .leading: .leading
        case .measure: .measure
        case .firstLineIndent, .before, .after, .indent, .itemSpacing: .spacing
        default: nil
        }
    }
    var supportsLibrary: Bool {
        role.isEditableInCurrentProfile && role.properties.contains(property) &&
            ([DocumentStyleProperty.font, .foreground, .surface].contains(property) || scaleKind != nil)
    }
    var libraryTitle: String {
        switch property {
        case .font: "Font Library"
        case .foreground: "Color Studio"
        case .surface: "Surface Studio"
        default: "Scale Library"
        }
    }
    var tokenPrefix: String {
        switch property {
        case .font: "font"
        case .foreground: "color"
        case .surface: "surface"
        default: "scale"
        }
    }
}

/// Value copies only. No live SwiftData object, URL or renderer code.
enum SemanticLibraryResource: Equatable, Sendable {
    case font(ThemeStudioFont)
    case color(ThemeStudioColor)
    case surface(ThemeStudioSurface)
    case scale(ThemeStudioScale)

    var pin: ThemeStudioSourcePin? {
        switch self {
        case .font(let value): value.pin
        case .color(let value): value.pin
        case .surface(let value): value.pin
        case .scale(let value): value.pin
        }
    }

    func matches(_ target: SemanticResourceTarget) -> Bool {
        guard target.supportsLibrary else { return false }
        switch self {
        case .font: return target.property == .font
        case .color: return target.property == .foreground
        case .surface: return target.property == .surface
        case .scale(let value): return target.scaleKind == value.kind
        }
    }
}

extension SemanticStyleWorkingDraft {
    /// Add an immutable role-local resource and bind the property in one
    /// transaction. Never replace an existing token, even if another role
    /// references it. Exact same imports are deduplicated.
    mutating func bindResource(_ resource: SemanticLibraryResource,
                               to target: SemanticResourceTarget) throws {
        guard definition.roleProfile.editableRoles.contains(target.role), resource.matches(target) else {
            throw ThemeStudioFailure.invalidRole(target.id)
        }
        switch resource {
        case .font(let value):
            // The current renderer accepts its closed system-font vocabulary,
            // not arbitrary managed face bytes. Never silently apply a fallback.
            guard value.pin == nil else { throw ReaderStyleEditFailure.resourceUnavailable(
                "Managed Font Studio faces need qualified renderer delivery.") }
        case .color(let value):
            guard value.pin?.library == "ColorStudio", value.alias == nil else {
                throw ThemeStudioFailure.invalidResource(target.id)
            }
        case .surface(let value):
            guard value.pin?.library == "SurfaceStudio",
                  value.lightAppearance != nil, value.darkAppearance != nil else {
                throw ThemeStudioFailure.invalidResource(target.id)
            }
        case .scale(let value):
            guard value.pin?.library == "ScaleLibrary", value.sourceUnit != nil else {
                throw ThemeStudioFailure.invalidResource(target.id)
            }
        }

        var candidate = definition
        let prefix = target.tokenPrefix + "/role-local/" + target.id.lowercased()
        let occupied = Set(candidate.fonts.map(\.id) + candidate.colors.map(\.id) +
            candidate.surfaces.map(\.id) + candidate.scales.map(\.id))
        var chosen: String?
        for index in 0...128 {
            let id = prefix + (index == 0 ? "" : "/\(index)")
            switch resource {
            case .font(var value):
                value.id = id
                if candidate.fonts.contains(value) { chosen = id }
                else if !occupied.contains(id) { candidate.fonts.append(value); chosen = id }
            case .color(var value):
                value.id = id
                if candidate.colors.contains(value) { chosen = id }
                else if !occupied.contains(id) { candidate.colors.append(value); chosen = id }
            case .surface(var value):
                value.id = id
                if candidate.surfaces.contains(value) { chosen = id }
                else if !occupied.contains(id) { candidate.surfaces.append(value); chosen = id }
            case .scale(var value):
                value.id = id
                if candidate.scales.contains(value) { chosen = id }
                else if !occupied.contains(id) { candidate.scales.append(value); chosen = id }
            }
            if chosen != nil { break }
        }
        guard let id = chosen else { throw ThemeStudioFailure.invalidResource(target.id) }
        candidate.formatVersion = max(candidate.formatVersion, 3)
        if target.role == .paper {
            guard target.property == .foreground,
                  let index = candidate.colors.firstIndex(where: { $0.id == "color/paper" }) else {
                throw ThemeStudioFailure.invalidRole(target.id)
            }
            candidate.colors[index].light = ""
            candidate.colors[index].dark = ""
            candidate.colors[index].alias = id
            candidate.colors[index].pin = nil
        } else {
            let index = candidate.styles.firstIndex { $0.role == target.role }
            var style = index.map { candidate.styles[$0] } ?? ThemeStudioStyle(role: target.role)
            var layout = style.layout ?? .init()
            switch target.property {
            case .font: style.fontRef = id
            case .foreground: style.foregroundRef = id
            case .surface: style.surfaceRef = id
            case .size: style.sizeRef = id
            case .leading: layout.leadingRef = id
            case .measure: layout.measureRef = id
            case .firstLineIndent: layout.firstLineIndent = .token(id)
            case .before: layout.before = .token(id)
            case .after: layout.after = .token(id)
            case .indent: layout.indent = .token(id)
            case .itemSpacing: layout.itemSpacing = .token(id)
            default: throw ThemeStudioFailure.invalidRole(target.id)
            }
            style.layout = layout.properties.isEmpty ? nil : layout
            if let index { candidate.styles[index] = style }
            else { candidate.styles.append(style) }
        }
        // Unlike an existing saved Theme, a new resource may not introduce
        // even a previously acknowledged fallback/effect warning on this role.
        try admit(candidate, exactResourceTarget: target)
    }

    /// Only tokens introduced in this draft may be collected. Preserve
    /// shared imported tokens while any role or color alias still uses them.
    private func removingUnusedLocalResources(_ input: ThemeStudioDefinition) -> ThemeStudioDefinition {
        var candidate = input
        var used = Set<String>()
        for style in candidate.styles {
            for id in [style.fontRef, style.foregroundRef, style.sizeRef, style.surfaceRef,
                       style.layout?.leadingRef, style.layout?.measureRef].compactMap({ $0 }) {
                used.insert(id)
            }
            for value in [style.layout?.firstLineIndent, style.layout?.before, style.layout?.after,
                          style.layout?.indent, style.layout?.itemSpacing] {
                if case .token(let id)? = value { used.insert(id) }
            }
        }
        // Traverse reachable aliases rather than keeping an unused chain.
        let originalColors = Set(base.colors.map(\.id))
        var colorIndex: [String: ThemeStudioColor] = [:]
        for color in candidate.colors { colorIndex[color.id] = color }
        let preservedColors = candidate.colors.filter {
            originalColors.contains($0.id) || !$0.id.hasPrefix("color/role-local/")
        }.map(\.id)
        var pending = Array(used.union(preservedColors))
        var visited = Set<String>()
        while let id = pending.popLast() {
            guard visited.insert(id).inserted else { continue }
            if let alias = colorIndex[id]?.alias {
                used.insert(alias)
                pending.append(alias)
            }
        }
        let baseFonts = Set(base.fonts.map(\.id))
        let baseSurfaces = Set(base.surfaces.map(\.id))
        let baseScales = Set(base.scales.map(\.id))
        candidate.fonts.removeAll {
            $0.id.hasPrefix("font/role-local/") && !baseFonts.contains($0.id) && !used.contains($0.id)
        }
        candidate.colors.removeAll {
            $0.id.hasPrefix("color/role-local/") && !originalColors.contains($0.id) && !used.contains($0.id)
        }
        candidate.surfaces.removeAll {
            $0.id.hasPrefix("surface/role-local/") && !baseSurfaces.contains($0.id) && !used.contains($0.id)
        }
        candidate.scales.removeAll {
            $0.id.hasPrefix("scale/role-local/") && !baseScales.contains($0.id) && !used.contains($0.id)
        }
        if candidate.styles == base.styles && candidate.fonts == base.fonts &&
            candidate.colors == base.colors && candidate.surfaces == base.surfaces &&
            candidate.scales == base.scales {
            candidate.formatVersion = base.formatVersion
        }
        return candidate
    }
}
