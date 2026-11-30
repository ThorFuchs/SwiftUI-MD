// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Metric authority is explicit. SwiftUI's generic Font is opaque;
/// an intrinsic zero-width probe is not a verified physical glyph advance.
public enum NativeSemanticReadingMetricSource: Equatable, Sendable {
    case fixedLogicalLength
    case coreTextNamedFace(postScriptName: String)
    case swiftUIIntrinsicZero
}

/// One selection, its already qualified body font and logical requests.
/// The measured width belongs to this exact selection, not a global cache.
/// Leading is still a logical ratio: not a native line-height receipt.
public struct NativeSemanticReadingGeometry {
    public let selection: SemanticStyleSelection
    public let logical: SemanticReadingGeometry
    public let bodyFont: NativeSemanticFontResolution
    public let metricSource: NativeSemanticReadingMetricSource
    /// Actual named-face advance or intrinsic SwiftUI zero probe width.
    /// Nil only for a fixed logical length.
    public let zeroWidthPoints: Double?
    public let requestedWidthPoints: Double

    /// Nil available width means an unconstrained host. Invalid/empty
    /// available width refuses; the host owns the surrounding layout.
    public func width(fitting availableWidth: Double?) -> Double? {
        nil
    }
}

/// NR09B.5b.1 RED: no measured native reading preparation yet.
/// The qualified typography and paint APIs remain untouched.
@MainActor
public enum NativeSemanticReadingRenderer {
    public static func prepare(selection: SemanticStyleSelection) -> NativeSemanticReadingGeometry? {
        nil
    }
}

/// Opt-in reading-column boundary; not a MarkdownView replacement.
/// Host supplies a finite positive usable width (or nil for intrinsic).
/// No parsing, clipping, attachment rebinding or font work in body.
/// RED: the actual frame is deliberately unimplemented.
@MainActor
public struct NativeSemanticReadingColumn<Content: View>: View {
    public let widthPoints: Double
    private let content: Content

    public init?(geometry: NativeSemanticReadingGeometry, availableWidth: Double? = nil,
                 @ViewBuilder content: () -> Content) {
        guard let width = geometry.width(fitting: availableWidth) else { return nil }
        self.widthPoints = width
        self.content = content()
    }

    public var body: some View { content }
}
