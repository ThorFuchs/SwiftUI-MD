// SPDX-License-Identifier: Apache-2.0

/// Nonnegative, finite point distances, bounded to keep layout arithmetic safe.
public struct BlockSpacing: Sendable, Equatable {
    public let before: Double
    public let after: Double

    public init?(before: Double, after: Double) {
        guard before.isFinite, after.isFinite,
              (0...4096).contains(before), (0...4096).contains(after) else { return nil }
        self.before = before
        self.after = after
    }

    public static let zero = Self(before: 0, after: 0)!
}

/// A deliberate sibling-spacing contract, not full CSS margin collapse.
/// The host owns outer padding; each interior gap is applied exactly once.
public enum BlockSpacingPolicy: Sendable, Equatable {
    case collapsed
    case additive

    public func gap(after previous: BlockSpacing, before next: BlockSpacing) -> Double {
        switch self {
        case .collapsed: max(previous.after, next.before)
        case .additive: previous.after + next.before
        }
    }

    public func gapsBefore(_ spacings: [BlockSpacing]) -> [Double] {
        guard !spacings.isEmpty else { return [] }
        return [0] + zip(spacings, spacings.dropFirst()).map { gap(after: $0.0, before: $0.1) }
    }
}
