import Foundation

/// Surface Studio's canonical profile. This is NOT a CSS rule, SwiftUI Shape,
/// or a Theme v0.5 token. SU02 adds native Mesh; CSS, images and exported
/// renderer projections still require separate, versioned acceptance gates.
enum SurfaceStudioError: Error, LocalizedError {
    case invalidName
    case invalidColor
    case invalidFill
    case invalidBorder
    case invalidShape
    case invalidShadow
    case invalidRevision
    case immutableBuiltin

    var errorDescription: String? {
        switch self {
        case .invalidName: "A Surface needs a name of 1–100 characters."
        case .invalidColor: "Use opaque sRGB #RRGGBB colors only."
        case .invalidFill: "Fill kind, stops and geometry must be bounded and valid."
        case .invalidBorder: "The border width, style or color is invalid."
        case .invalidShape: "Use a corner radius between 0 and 64 points."
        case .invalidShadow: "Shadow opacity, offsets, blur or color is out of range."
        case .invalidRevision: "This Surface changed in another editor. Reopen before saving."
        case .immutableBuiltin: "Built-in Surfaces cannot be overwritten. Duplicate to customize."
        }
    }
}

struct SurfaceRGB: Codable, Equatable, Hashable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    init(hex: String) throws {
        let value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.count == 7, value.first == "#",
              let parsed = UInt32(value.dropFirst(), radix: 16) else {
            throw SurfaceStudioError.invalidColor
        }
        red = UInt8((parsed >> 16) & 255)
        green = UInt8((parsed >> 8) & 255)
        blue = UInt8(parsed & 255)
    }

    init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    var hex: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }

    private var luminance: Double {
        func linear(_ v: UInt8) -> Double {
            let channel = Double(v) / 255
            return channel <= 0.04045 ? channel / 12.92
                : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green)
            + 0.0722 * linear(blue)
    }

    func contrastRatio(with other: SurfaceRGB) -> Double {
        (max(luminance, other.luminance) + 0.05)
            / (min(luminance, other.luminance) + 0.05)
    }
}

enum SurfaceFillKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case solid = "Solid"
    case linear = "Linear"
    case radial = "Radial"
    case mesh = "Mesh"

    var id: String { rawValue }
}

struct SurfaceColorStop: Codable, Equatable, Sendable {
    var position: Double
    var colorHex: String

    func validated() throws -> SurfaceColorStop {
        guard position.isFinite, (0...1).contains(position) else {
            throw SurfaceStudioError.invalidFill
        }
        var value = self
        value.colorHex = try SurfaceRGB(hex: colorHex).hex
        return value
    }
}

struct SurfaceFill: Codable, Equatable, Sendable {
    var kind: SurfaceFillKind
    var stops: [SurfaceColorStop]
    /// In degrees; 0° points from left to right in the native preview.
    var angleDegrees: Double = 0
    /// Normalized radial focal position.
    var centerX: Double = 0.5
    var centerY: Double = 0.5
    /// Relative to the longest preview side.
    var radiusFraction: Double = 0.75
    /// Optional for legacy SU01 records. Required only when kind == .mesh.
    /// Codable decodes absent keys as nil without rewriting existing records.
    var mesh: SurfaceMesh? = nil

    static func solid(_ color: String) -> SurfaceFill {
        SurfaceFill(kind: .solid, stops: [
            SurfaceColorStop(position: 0, colorHex: color)
        ])
    }

    static func gradient(
        _ kind: SurfaceFillKind, _ colors: [String],
        angle: Double = 0,
        centerX: Double = 0.5, centerY: Double = 0.5,
        radius: Double = 0.75
    ) -> SurfaceFill {
        let denominator = max(1, colors.count - 1)
        return SurfaceFill(
            kind: kind,
            stops: colors.enumerated().map { index, color in
                SurfaceColorStop(
                    position: Double(index) / Double(denominator),
                    colorHex: color
                )
            },
            angleDegrees: angle, centerX: centerX,
            centerY: centerY, radiusFraction: radius
        )
    }

    func validated() throws -> SurfaceFill {
        if kind == .mesh {
            guard stops.isEmpty, let mesh else {
                throw SurfaceStudioError.invalidFill
            }
            var result = self
            result.mesh = try mesh.validated()
            return result
        }
        guard mesh == nil else { throw SurfaceStudioError.invalidFill }
        guard angleDegrees.isFinite,
              (-360...360).contains(angleDegrees),
              centerX.isFinite, (0...1).contains(centerX),
              centerY.isFinite, (0...1).contains(centerY),
              radiusFraction.isFinite, (0.1...2).contains(radiusFraction)
        else { throw SurfaceStudioError.invalidFill }
        let expected = kind == .solid ? 1...1 : 2...6
        guard expected.contains(stops.count) else {
            throw SurfaceStudioError.invalidFill
        }

        var normalized: [SurfaceColorStop] = []
        for stop in stops {
            let value = try stop.validated()
            if let previous = normalized.last,
               value.position <= previous.position {
                throw SurfaceStudioError.invalidFill
            }
            normalized.append(value)
        }
        // The normalized gradient occupies the whole Surface. Do not silently
        // extrapolate colors outside unspecified edge stops.
        guard normalized.first?.position == 0,
              kind == .solid || normalized.last?.position == 1 else {
            throw SurfaceStudioError.invalidFill
        }
        var result = self
        result.stops = normalized
        return result
    }

    /// Converting fill type is explicit. Other Surface properties stay intact.
    func converted(to kind: SurfaceFillKind) -> SurfaceFill {
        guard self.kind != kind else { return self }
        switch kind {
        case .mesh:
            return SurfaceFill(
                kind: .mesh, stops: [],
                mesh: SurfaceMesh.seeded(from: self)
            )
        case .solid:
            return .solid(
                mesh?.vertices[4].colorHex
                    ?? stops.first?.colorHex ?? "#FAF7F0"
            )
        case .linear, .radial:
            if let mesh {
                return .gradient(kind, [
                    mesh.vertices.first?.colorHex ?? "#FAF7F0",
                    mesh.vertices.last?.colorHex ?? "#B6CFC8"
                ])
            }
            if stops.count >= 2 {
                var result = self
                result.kind = kind
                return result
            }
            let source = stops.first?.colorHex ?? "#FAF7F0"
            return .gradient(kind, [source, "#B6CFC8"])
        }
    }

    mutating func appendStop() {
        guard kind == .linear || kind == .radial, stops.count < 6 else { return }
        let gaps = zip(stops, stops.dropFirst()).enumerated().map { i, pair in
            (index: i, gap: pair.1.position - pair.0.position)
        }
        guard let largest = gaps.max(by: { $0.gap < $1.gap }) else { return }
        let first = stops[largest.index]
        let last = stops[largest.index + 1]
        stops.insert(
            SurfaceColorStop(
                position: (first.position + last.position) / 2,
                colorHex: first.colorHex
            ), at: largest.index + 1
        )
    }

    mutating func removeStop(at index: Int) {
        guard kind == .linear || kind == .radial, stops.count > 2,
              index > 0, index < stops.count - 1 else { return }
        stops.remove(at: index)
    }
}

enum SurfaceBorderStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case none = "None"
    case solid = "Solid"
    case dashed = "Dashed"

    var id: String { rawValue }
}

struct SurfaceBorder: Codable, Equatable, Sendable {
    var style: SurfaceBorderStyle = .none
    var width: Double = 0
    var colorHex: String = "#C3D1CF"

    func validated() throws -> SurfaceBorder {
        guard width.isFinite, (0...12).contains(width),
              (style == .none && width == 0)
                || (style != .none && width > 0) else {
            throw SurfaceStudioError.invalidBorder
        }
        var result = self
        result.colorHex = try SurfaceRGB(hex: colorHex).hex
        return result
    }
}

struct SurfaceShadow: Codable, Equatable, Sendable {
    var enabled = false
    var colorHex = "#000000"
    var opacity: Double = 0.12
    var blur: Double = 16
    var offsetX: Double = 0
    var offsetY: Double = 4

    func validated() throws -> SurfaceShadow {
        guard opacity.isFinite, (0...0.5).contains(opacity),
              blur.isFinite, (0...64).contains(blur),
              offsetX.isFinite, (-40...40).contains(offsetX),
              offsetY.isFinite, (-40...40).contains(offsetY) else {
            throw SurfaceStudioError.invalidShadow
        }
        var result = self
        result.colorHex = try SurfaceRGB(hex: colorHex).hex
        return result
    }
}

struct SurfaceAppearance: Codable, Equatable, Sendable {
    var fill: SurfaceFill
    var textColorHex: String
    var border: SurfaceBorder = SurfaceBorder()
    var cornerRadius: Double = 12
    var shadow: SurfaceShadow = SurfaceShadow()

    func validated() throws -> SurfaceAppearance {
        guard cornerRadius.isFinite, (0...64).contains(cornerRadius) else {
            throw SurfaceStudioError.invalidShape
        }
        var result = self
        result.fill = try fill.validated()
        result.textColorHex = try SurfaceRGB(hex: textColorHex).hex
        result.border = try border.validated()
        result.shadow = try shadow.validated()
        return result
    }
}

enum SurfaceMode: String, CaseIterable, Sendable, Identifiable {
    case light = "Light", dark = "Dark"
    var id: String { rawValue }
}

struct SurfaceDraft: Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var notes: String
    var category: String
    var light: SurfaceAppearance
    var dark: SurfaceAppearance
    /// nil means new personal Surface; a value pins saved revision.
    var baseRevision: Int?

    func appearance(for mode: SurfaceMode) -> SurfaceAppearance {
        mode == .light ? light : dark
    }

    func validated() throws -> SurfaceDraft {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...100).contains(cleanName.count),
              category.count <= 60, notes.count <= 500 else {
            throw SurfaceStudioError.invalidName
        }
        var result = self
        result.name = cleanName
        result.light = try light.validated()
        result.dark = try dark.validated()
        return result
    }
}

enum SurfaceOrigin: String, Sendable {
    case builtin
    case personal
}

struct SurfaceSnapshot: Identifiable, Sendable, Equatable {
    let id: UUID
    let name: String
    let notes: String
    let category: String
    let light: SurfaceAppearance
    let dark: SurfaceAppearance
    let revision: Int
    let origin: SurfaceOrigin

    var isBuiltin: Bool { origin == .builtin }

    func appearance(for mode: SurfaceMode) -> SurfaceAppearance {
        mode == .light ? light : dark
    }

    func editableDraft() -> SurfaceDraft {
        SurfaceDraft(
            id: id, name: name, notes: notes, category: category,
            light: light, dark: dark, baseRevision: revision
        )
    }

    func duplicateDraft() -> SurfaceDraft {
        SurfaceDraft(
            id: UUID(), name: name + " Copy", notes: notes,
            category: category, light: light, dark: dark,
            baseRevision: nil
        )
    }
}

/// Stable builtins; category is aesthetic, never a semantic Markdown role.
/// Paper & Sage is the genuine SU02 native 3x3 Mesh reference fixture.
enum SurfaceStudioBuiltins {
    static let all: [SurfaceSnapshot] = [
        preset(
            "550E8400-E29B-41D4-A716-446655440101",
            "Quiet Paper", "Editorial", "Warm, quiet paper for reading.",
            light: SurfaceAppearance(fill: .solid("#FAF7F0"),
                                     textColorHex: "#242D30"),
            dark: SurfaceAppearance(fill: .solid("#25292B"),
                                    textColorHex: "#ECECE5")
        ),
        preset(
            "550E8400-E29B-41D4-A716-446655440102",
            "Paper & Sage", "Editorial",
            "Calm native 3x3 Paper & Sage mesh; edit nine vertices in your own copy.",
            light: SurfaceAppearance(
                fill: SurfaceFill(
                    kind: .mesh, stops: [],
                    mesh: .paperAndSage(.light)
                ),
                textColorHex: "#18353A", cornerRadius: 14
            ),
            dark: SurfaceAppearance(
                fill: SurfaceFill(
                    kind: .mesh, stops: [],
                    mesh: .paperAndSage(.dark)
                ),
                textColorHex: "#F1F5EE", cornerRadius: 14
            )
        ),
        preset(
            "550E8400-E29B-41D4-A716-446655440103",
            "Editorial Petrol", "Editorial",
            "Deep petrol with a calm blue-green radial atmosphere.",
            light: SurfaceAppearance(
                fill: .gradient(.radial, ["#D8EEE8", "#A1C7C7", "#4F8890"],
                                centerX: 0.20, centerY: 0.10, radius: 1.3),
                textColorHex: "#163740"
            ),
            dark: SurfaceAppearance(
                fill: .gradient(.radial, ["#246D68", "#16474D", "#10313F"],
                                centerX: 0.80, centerY: 0.15, radius: 1.2),
                textColorHex: "#EDF3EC"
            )
        ),
        preset(
            "550E8400-E29B-41D4-A716-446655440104",
            "Soft Frame", "Minimal",
            "Subtle light and dark framed panels.",
            light: SurfaceAppearance(
                fill: .solid("#F4F5F4"), textColorHex: "#303B40",
                border: SurfaceBorder(
                    style: .solid, width: 1, colorHex: "#BAC7CA"
                ), cornerRadius: 14,
                shadow: SurfaceShadow(enabled: true, opacity: 0.10)
            ),
            dark: SurfaceAppearance(
                fill: .solid("#293337"), textColorHex: "#F1F4F2",
                border: SurfaceBorder(
                    style: .solid, width: 1, colorHex: "#67797A"
                ), cornerRadius: 14,
                shadow: SurfaceShadow(enabled: true, opacity: 0.15)
            )
        ),
        preset(
            "550E8400-E29B-41D4-A716-446655440105",
            "Technical Slate", "Technical",
            "Neutral gradient for structured technical content.",
            light: SurfaceAppearance(
                fill: .gradient(.linear, ["#EFF1F4", "#D1D8E1"],
                                angle: 28),
                textColorHex: "#263447", cornerRadius: 8
            ),
            dark: SurfaceAppearance(
                fill: .gradient(.linear, ["#34404B", "#202B35"],
                                angle: 28),
                textColorHex: "#ECF1F5", cornerRadius: 8
            )
        ),
        preset(
            "550E8400-E29B-41D4-A716-446655440106",
            "Warm Note", "Editorial",
            "Softly lit warm-colored editorial surface.",
            light: SurfaceAppearance(
                fill: .gradient(.radial, ["#FFF3E2", "#F7E7D0", "#E6D1BF"],
                                centerX: 0.15, centerY: 0.20, radius: 1.2),
                textColorHex: "#4B3528", cornerRadius: 14
            ),
            dark: SurfaceAppearance(
                fill: .gradient(.radial, ["#795342", "#47352F", "#302929"],
                                centerX: 0.10, centerY: 0.25, radius: 1.2),
                textColorHex: "#FAEEE3", cornerRadius: 14
            )
        )
    ]

    private static func preset(
        _ uuid: String, _ name: String, _ category: String, _ notes: String,
        light: SurfaceAppearance, dark: SurfaceAppearance
    ) -> SurfaceSnapshot {
        SurfaceSnapshot(
            id: UUID(uuidString: uuid)!,
            name: name, notes: notes, category: category,
            light: light, dark: dark, revision: 1, origin: .builtin
        )
    }
}
