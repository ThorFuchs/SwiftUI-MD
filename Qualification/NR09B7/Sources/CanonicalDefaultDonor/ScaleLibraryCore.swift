import Foundation

/// Resource-only values. No semantic Markdown role, CSS selector, or renderer
/// property is stored here. Consumers later pin a ScaleSet revision into a
/// Theme and bind individual typed steps in Style Studio.
enum ScaleFamily: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case spacing
    case typeSize
    case leading
    case measure

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spacing: "Spacing"
        case .typeSize: "Type Size"
        case .leading: "Leading"
        case .measure: "Measure"
        }
    }

    var summary: String {
        switch self {
        case .spacing: "Harmonious lengths — no padding or margin assignment yet"
        case .typeSize: "Reusable typographic size steps — not H1/H2 styles"
        case .leading: "Unitless line-height factors — not Typst par.leading"
        case .measure: "Reusable width values — not bound to a document"
        }
    }

    var acceptedUnits: [ScaleUnit] {
        switch self {
        case .leading: [.ratio]
        case .spacing, .typeSize, .measure: [.px, .rem]
        }
    }

    func accepts(_ value: Double, unit: ScaleUnit) -> Bool {
        guard value.isFinite, acceptedUnits.contains(unit) else { return false }
        switch self {
        case .spacing:
            return value > 0 && value <= (unit == .px ? 512 : 32)
        case .typeSize:
            return value >= (unit == .px ? 6 : 0.375)
                && value <= (unit == .px ? 128 : 8)
        case .measure:
            return value > 0 && value <= (unit == .px ? 2000 : 125)
        case .leading:
            return (0.8...3).contains(value)
        }
    }
}

enum ScaleUnit: String, Codable, CaseIterable, Sendable {
    case px, rem, ratio

    var symbol: String {
        self == .ratio ? "×" : rawValue
    }
}

enum ScaleLibraryError: LocalizedError {
    case invalidName
    case invalidGroups
    case invalidSteps
    case invalidUnit
    case outOfRange
    case unordered
    case staleRevision
    case immutableBuiltin

    var errorDescription: String? {
        switch self {
        case .invalidName: "Give the scale set a name of 1–100 characters."
        case .invalidGroups: "A scale set needs one each of Spacing, Type Size, Leading and Measure."
        case .invalidSteps: "Each scale requires 2–16 unique named steps (e.g. xs, sm, md)."
        case .invalidUnit: "Leading requires a factor. Other scale families require px or rem."
        case .outOfRange: "All scale values must be finite and within their type-specific limits."
        case .unordered: "Scale steps must be strictly increasing in the declared unit."
        case .staleRevision: "The scale set changed elsewhere. Reopen before saving."
        case .immutableBuiltin: "Built-in scale sets are immutable. Duplicate to customize."
        }
    }
}

struct ScaleStep: Codable, Hashable, Identifiable, Sendable {
    var id: String
    var label: String
    var value: Double

    /// Stable technical step IDs, not property names such as 'margin-top'.
    static func validID(_ id: String) -> Bool {
        guard (1...32).contains(id.count),
              id.first != "-", id.last != "-" else { return false }
        return id.utf8.allSatisfy {
            (97...122).contains(Int($0))
                || (48...57).contains(Int($0)) || $0 == 45
        }
    }
}

struct ScaleGroup: Codable, Hashable, Identifiable, Sendable {
    var family: ScaleFamily
    var unit: ScaleUnit
    var steps: [ScaleStep]

    var id: ScaleFamily { family }

    func validated() throws -> ScaleGroup {
        guard family.acceptedUnits.contains(unit) else {
            throw ScaleLibraryError.invalidUnit
        }
        guard (2...16).contains(steps.count),
              Set(steps.map(\.id)).count == steps.count else {
            throw ScaleLibraryError.invalidSteps
        }
        var prior = -Double.infinity
        for step in steps {
            guard ScaleStep.validID(step.id),
                  !step.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  step.label.count <= 60 else {
                throw ScaleLibraryError.invalidSteps
            }
            guard family.accepts(step.value, unit: unit) else {
                throw ScaleLibraryError.outOfRange
            }
            guard step.value > prior else {
                throw ScaleLibraryError.unordered
            }
            prior = step.value
        }
        return self
    }

    func step(named id: String) -> ScaleStep? {
        steps.first(where: { $0.id == id })
    }
}

struct ScaleSetDraft: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var notes: String
    var groups: [ScaleGroup]
    /// nil means a new personal object; a number pins a personal revision.
    var baseRevision: Int?

    func validated() throws -> ScaleSetDraft {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, normalized.count <= 100 else {
            throw ScaleLibraryError.invalidName
        }
        guard groups.count == ScaleFamily.allCases.count,
              Set(groups.map(\.family)).count == groups.count else {
            throw ScaleLibraryError.invalidGroups
        }
        for group in groups { _ = try group.validated() }
        var result = self
        result.name = normalized
        result.notes = String(notes.prefix(500))
        result.groups = groups.sorted {
            (ScaleFamily.allCases.firstIndex(of: $0.family) ?? 99)
                < (ScaleFamily.allCases.firstIndex(of: $1.family) ?? 99)
        }
        return result
    }

    func group(_ family: ScaleFamily) -> ScaleGroup? {
        groups.first(where: { $0.family == family })
    }
}

enum ScaleSetOrigin: String, Codable, Sendable {
    case builtin
    case personal
}

struct ScaleSetSnapshot: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let notes: String
    let groups: [ScaleGroup]
    let revision: Int
    let origin: ScaleSetOrigin

    func editableDraft() -> ScaleSetDraft {
        ScaleSetDraft(
            id: id, name: name, notes: notes, groups: groups,
            baseRevision: revision
        )
    }

    func personalCopy() -> ScaleSetDraft {
        ScaleSetDraft(
            id: UUID(), name: name + " Copy", notes: notes,
            groups: groups, baseRevision: nil
        )
    }
}

/// Stable, versioned, immutable builtins. The IDs and step names are
/// intentionally deterministic; settings are not associated with H1/H2,
/// a CSS selector, a PDF paragraph, or any Theme role.
enum ScaleLibraryBuiltins {
    static let all: [ScaleSetSnapshot] = [
        make(
            "550E8400-E29B-41D4-B716-446655440010",
            "Editorial Rhythm", "Balanced editorial reading proportions.",
            spaces: [4, 8, 12, 16, 24, 32, 48],
            type: [0.75, 0.875, 1, 1.125, 1.375, 1.75],
            leading: [1.25, 1.5, 1.75],
            measure: [36, 52, 68]
        ),
        make(
            "550E8400-E29B-41D4-B716-446655440011",
            "Compact", "Dense but legible editorial rhythm.",
            spaces: [3, 6, 9, 12, 18, 24, 36],
            type: [0.75, 0.875, 1, 1.0625, 1.25, 1.5],
            leading: [1.15, 1.4, 1.6],
            measure: [32, 44, 56]
        ),
        make(
            "550E8400-E29B-41D4-B716-446655440012",
            "Spacious", "A generous rhythm for large, quiet layouts.",
            spaces: [6, 12, 18, 24, 36, 48, 72],
            type: [0.75, 0.9, 1, 1.2, 1.5, 2],
            leading: [1.35, 1.6, 1.85],
            measure: [40, 60, 80]
        )
    ]

    private static func make(
        _ id: String, _ name: String, _ notes: String,
        spaces: [Double], type: [Double],
        leading: [Double], measure: [Double]
    ) -> ScaleSetSnapshot {
        func group(
            _ family: ScaleFamily, unit: ScaleUnit,
            values: [Double], ids: [String]
        ) -> ScaleGroup {
            ScaleGroup(
                family: family, unit: unit,
                steps: zip(ids, values).map { key, value in
                    ScaleStep(id: key, label: key.uppercased(), value: value)
                }
            )
        }
        let groups: [ScaleGroup] = [
            group(.spacing, unit: .px, values: spaces,
                  ids: ["xs", "sm", "md", "lg", "xl", "2xl", "3xl"]),
            group(.typeSize, unit: .rem, values: type,
                  ids: ["xs", "sm", "base", "lg", "xl", "2xl"]),
            group(.leading, unit: .ratio, values: leading,
                  ids: ["tight", "normal", "relaxed"]),
            group(.measure, unit: .rem, values: measure,
                  ids: ["narrow", "standard", "wide"])
        ]
        return ScaleSetSnapshot(
            id: UUID(uuidString: id)!, name: name, notes: notes,
            groups: groups, revision: 1, origin: .builtin
        )
    }
}
