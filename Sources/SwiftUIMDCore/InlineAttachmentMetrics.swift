// SPDX-License-Identifier: Apache-2.0

/// Explicit typographic geometry in logical points. The baseline is ascent
/// points below the top of the artwork; descent is positive below it.
/// Bounds are provisional admission limits, not a screen-width guarantee.
public struct InlineAttachmentMetrics: Sendable, Hashable {
    public let width: Double
    public let ascent: Double
    public let descent: Double

    public var height: Double { ascent + descent }
    public var baselineOffset: Double { -descent }

    public init?(width: Double, ascent: Double, descent: Double) {
        guard width.isFinite, ascent.isFinite, descent.isFinite,
              (1...1024).contains(width), ascent >= 0, descent >= 0,
              (1...1024).contains(ascent + descent) else { return nil }
        self.width = width
        self.ascent = ascent
        self.descent = descent
    }

    /// Providers choose the scale before presentation. No implicit stretching
    /// to fit the viewport or re-typesetting inside a SwiftUI body.
    public func scaled(by factor: Double) -> Self? {
        guard factor.isFinite, factor > 0 else { return nil }
        return .init(width: width * factor, ascent: ascent * factor, descent: descent * factor)
    }
}
