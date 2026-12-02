// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Prepared geometry for an actual list item. The sequence identifies its
/// already prepared children; no marker or synthetic paragraph is inserted.
public struct NativeSemanticListItemPlacement: Identifiable {
    public let geometry: SemanticListItemGeometry
    public var id: PreparedNodeID { geometry.id }
    public let sequence: SemanticBlockSequenceID
    public let marker: NativeSemanticMarkerPreparation
}

public struct NativeSemanticListPlacement {
    public let geometry: SemanticListGeometry
    public let availableWidth: Double
    public let effectiveIndent: Double
    public let markerGap: Double
    public let childWidth: Double
    public let items: [NativeSemanticListItemPlacement]
}

public struct NativeSemanticQuotePlacement {
    public let geometry: SemanticQuoteGeometry
    public let sequence: SemanticBlockSequenceID
    public let availableWidth: Double
    public let childWidth: Double
    public let surface: NativeSemanticSurfaceView
    public let railColor: Color
}

/// Scoped placement boundary: caller owns the admitted semantic context and
/// supplies actual sequence identities. Native marker measurement and local
/// geometry preparation happen outside body. No parsing or resource access.
@MainActor
public enum NativeSemanticCompoundPlacementRenderer {
    public static func prepareList(_ geometry: SemanticListGeometry,
        itemSequences: [SemanticBlockSequenceID], availableWidth: Double)
        -> NativeSemanticListPlacement? {
        // Deliberate RED scaffold. Inside markers are not an HStack proxy.
        nil
    }

    public static func prepareQuote(_ geometry: SemanticQuoteGeometry,
        sequence: SemanticBlockSequenceID, availableWidth: Double)
        -> NativeSemanticQuotePlacement? {
        // Deliberate RED scaffold.
        nil
    }
}

@MainActor
public struct NativeSemanticListPlacementView<Content: View>: View {
    public let preparation: NativeSemanticListPlacement
    private let content: (SemanticBlockSequenceID) -> Content

    public init(preparation: NativeSemanticListPlacement,
        @ViewBuilder content: @escaping (SemanticBlockSequenceID) -> Content) {
        self.preparation = preparation
        self.content = content
    }

    public var body: some View { EmptyView() } // RED scaffold
}

@MainActor
public struct NativeSemanticQuotePlacementView<Content: View>: View {
    public let preparation: NativeSemanticQuotePlacement
    private let content: (SemanticBlockSequenceID) -> Content

    public init(preparation: NativeSemanticQuotePlacement,
        @ViewBuilder content: @escaping (SemanticBlockSequenceID) -> Content) {
        self.preparation = preparation
        self.content = content
    }

    public var body: some View { EmptyView() } // RED scaffold
}
