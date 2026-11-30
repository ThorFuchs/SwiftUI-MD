// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

/// One item-owned native marker preparation, never a new source ID.
/// Task state is immutable. V1 may retain an ordinary ordered marker
/// alongside the legacy read-only checkbox.
public struct NativeSemanticMarkerPreparation {
    public let itemID: PreparedNodeID
    public let ordinaryLabel: SemanticMarkerLabel?
    public let ordinaryFont: NativeSemanticFontResolution?
    public let ordinaryForeground: SemanticForegroundValue?
    public let ordinaryGlyphSizePoints: Double?
    public let taskMarker: SemanticTaskMarkerRequest?
}

@MainActor
public enum NativeSemanticMarkerRenderer {
    /// B.6b.2 RED: no formatting, font work or native paint yet.
    public static func prepare(_ item: SemanticListItemGeometry) -> NativeSemanticMarkerPreparation? {
        nil
    }
}

@MainActor
public struct NativeSemanticMarkerView: View {
    public let preparation: NativeSemanticMarkerPreparation
    public init(preparation: NativeSemanticMarkerPreparation) {
        self.preparation = preparation
    }
    // Deliberately unimplemented; no editable task control.
    public var body: some View { Color.clear }
}
