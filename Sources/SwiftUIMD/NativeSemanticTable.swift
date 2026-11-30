// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

public struct NativeSemanticTableCellPreparation: Identifiable {
    public let geometry: SemanticTableCellGeometry
    public var id: PreparedNodeID { geometry.id }
    public let paint: NativeSemanticPaintPreparation
    public let widthPoints: Double
    public let measuredHeightPoints: Double
    fileprivate let surfaceView: NativeSemanticSurfaceView
}

public struct NativeSemanticTableRowPreparation: Identifiable {
    public let geometry: SemanticTableRowGeometry
    public var id: PreparedNodeID { geometry.id }
    public let originY: Double
    public let heightPoints: Double
    public let cells: [NativeSemanticTableCellPreparation]
    fileprivate let surfaceView: NativeSemanticSurfaceView
}

/// One prepared native v2 table at a host-supplied usable width.
/// The content may be wider than its viewport; the two are distinct.
public struct NativeSemanticTablePreparation {
    public let geometry: SemanticTableGeometry
    public let selection: SemanticStyleSelection
    public let revision: UUID
    public let tracks: SemanticTableTrackLayout
    public let contentHeightPoints: Double
    public let rows: [NativeSemanticTableRowPreparation]
    fileprivate let surfaceView: NativeSemanticSurfaceView
}

@MainActor
public enum NativeSemanticTableRenderer {
    /// RED: explicit typed cell bindings, no new parsing or resource access.
    public static func prepare(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection,
        availableWidth: Double, style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:]) throws
        -> NativeSemanticTablePreparation? {
        nil
    }
}

/// The complete table content, not the scroll viewport. Allows a host
/// to inspect/offscreen-render the full content without a scroll surface.
@MainActor
public struct NativeSemanticTableContentView: View {
    public let preparation: NativeSemanticTablePreparation
    public init(preparation: NativeSemanticTablePreparation) {
        self.preparation = preparation
    }
    public var body: some View { Color.clear }
}

/// Owns the table viewport and local outer spacing, not sibling collapse.
@MainActor
public struct NativeSemanticTableView: View {
    public let preparation: NativeSemanticTablePreparation
    public init(preparation: NativeSemanticTablePreparation) {
        self.preparation = preparation
    }
    public var body: some View { NativeSemanticTableContentView(preparation: preparation) }
}
