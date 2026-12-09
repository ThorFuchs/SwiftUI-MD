import Foundation

/// SU02 v1: fixed 3x3 row-major topology. Each vertex has a stable index,
/// opaque sRGB color and normalized position; no arbitrary paths or CSS.
struct SurfaceMeshVertex: Codable, Equatable, Identifiable, Sendable {
    let id: Int
    var x: Double
    var y: Double
    var colorHex: String
}

struct SurfaceMesh: Codable, Equatable, Sendable {
    var schemaVersion: Int = 1
    var width: Int = 3
    var height: Int = 3
    var vertices: [SurfaceMeshVertex]
    /// Opaque background outside the mesh, never a transparent Paper sample.
    var backgroundHex: String = "#F9F6EA"
    /// Native SwiftUI cubic color interpolation. Not a fictitious strength %.
    var smoothsColors: Bool = true

    private static let baseline: [(Double, Double)] = [
        (0, 0), (0.5, 0), (1, 0),
        (0, 0.5), (0.5, 0.5), (1, 0.5),
        (0, 1), (0.5, 1), (1, 1)
    ]

    static func palette(
        _ colors: [String],
        background: String = "#F9F6EA"
    ) -> SurfaceMesh {
        SurfaceMesh(
            vertices: baseline.enumerated().map { index, location in
                SurfaceMeshVertex(
                    id: index, x: location.0, y: location.1,
                    colorHex: colors.indices.contains(index)
                        ? colors[index] : background
                )
            },
            backgroundHex: background
        )
    }

    /// Converting a solid/1-D gradient creates an editable seed, not a claim
    /// of visual or pixel equivalence to the source gradient.
    static func seeded(from source: SurfaceFill) -> SurfaceMesh {
        let first = source.stops.first?.colorHex ?? "#F9F6EA"
        let last = source.stops.last?.colorHex ?? first
        let a = (try? SurfaceRGB(hex: first)) ?? SurfaceRGB(red: 249, green: 246, blue: 234)
        let b = (try? SurfaceRGB(hex: last)) ?? a
        func interpolate(_ t: Double) -> String {
            func component(_ a: UInt8, _ b: UInt8) -> UInt8 {
                UInt8((Double(a) * (1 - t) + Double(b) * t).rounded())
            }
            return SurfaceRGB(
                red: component(a.red, b.red),
                green: component(a.green, b.green),
                blue: component(a.blue, b.blue)
            ).hex
        }
        return palette(
            (0..<9).map { index in
                interpolate(Double(index / 3 + index % 3) / 4)
            },
            background: a.hex
        )
    }

    /// Curated nine-vertex reference; deliberately not labeled pixel-exact
    /// reconstruction of the concept artwork.
    static func paperAndSage(_ mode: SurfaceMode) -> SurfaceMesh {
        let colors: [String] = mode == .light
            ? [
                "#F9F6EA", "#F4F6EB", "#E2EFE4",
                "#F5F6EC", "#E5EEE0", "#CDE3D8",
                "#E9F0E6", "#D1E4D9", "#B7D3CA"
            ]
            : [
                "#234F4A", "#24534D", "#315650",
                "#1B4145", "#28534E", "#2B5355",
                "#172F37", "#1D3F42", "#1F3037"
            ]
        var mesh = palette(
            colors, background: mode == .light ? "#F9F6EA" : "#234F4A"
        )
        mesh.vertices[1].x = 0.52
        mesh.vertices[3].y = 0.48
        mesh.vertices[4].x = 0.56
        mesh.vertices[4].y = 0.53
        mesh.vertices[5].y = 0.46
        mesh.vertices[7].x = 0.45
        return mesh
    }

    /// Reject, do not silently repair, a corrupt stored topology.
    func validated() throws -> SurfaceMesh {
        guard schemaVersion == 1, width == 3, height == 3,
              vertices.count == 9 else {
            throw SurfaceStudioError.invalidFill
        }
        var result = self
        result.backgroundHex = try SurfaceRGB(hex: backgroundHex).hex
        for index in vertices.indices {
            let point = vertices[index]
            guard point.id == index,
                  point.x.isFinite, point.y.isFinite,
                  (0...1).contains(point.x), (0...1).contains(point.y)
            else { throw SurfaceStudioError.invalidFill }
            let row = index / 3
            let column = index % 3
            // All four corners are fixed. Other boundary vertices remain on
            // their respective edge even when moved by the pointer.
            if (row == 0 && point.y != 0)
                || (row == 2 && point.y != 1)
                || (column == 0 && point.x != 0)
                || (column == 2 && point.x != 1) {
                throw SurfaceStudioError.invalidFill
            }
            result.vertices[index].colorHex = try SurfaceRGB(hex: point.colorHex).hex
        }
        let gap = 0.08
        for row in 0..<3 {
            for column in 0..<2 {
                let a = vertices[row * 3 + column]
                let b = vertices[row * 3 + column + 1]
                guard b.x - a.x >= gap else {
                    throw SurfaceStudioError.invalidFill
                }
            }
        }
        for column in 0..<3 {
            for row in 0..<2 {
                let a = vertices[row * 3 + column]
                let b = vertices[(row + 1) * 3 + column]
                guard b.y - a.y >= gap else {
                    throw SurfaceStudioError.invalidFill
                }
            }
        }
        // Each cell must remain a strictly convex, positively oriented quad.
        // This is stronger than row/column ordering and prevents local folds.
        for row in 0..<2 {
            for column in 0..<2 {
                let a = vertices[row * 3 + column]
                let b = vertices[row * 3 + column + 1]
                let c = vertices[(row + 1) * 3 + column + 1]
                let d = vertices[(row + 1) * 3 + column]
                let quad = [a, b, c, d]
                for i in 0..<4 {
                    let p = quad[i]
                    let q = quad[(i + 1) % 4]
                    let r = quad[(i + 2) % 4]
                    let cross = (q.x - p.x) * (r.y - q.y)
                        - (q.y - p.y) * (r.x - q.x)
                    guard cross > 0.0005 else {
                        throw SurfaceStudioError.invalidFill
                    }
                }
            }
        }
        return result
    }

    func movedVertex(at index: Int, x: Double, y: Double) -> SurfaceMesh? {
        guard vertices.indices.contains(index),
              x.isFinite, y.isFinite else { return nil }
        let row = index / 3
        let column = index % 3
        if row != 1 && column != 1 { return nil }
        var candidate = self
        if column == 1 {
            candidate.vertices[index].x = min(1, max(0, x))
        }
        if row == 1 {
            candidate.vertices[index].y = min(1, max(0, y))
        }
        return try? candidate.validated()
    }

    /// Explicit grid reset keeps every vertex ID and its color untouched.
    func resettingGeometry() -> SurfaceMesh {
        var copy = self
        for i in 0..<min(vertices.count, Self.baseline.count) {
            copy.vertices[i].x = Self.baseline[i].0
            copy.vertices[i].y = Self.baseline[i].1
        }
        return copy
    }
}
