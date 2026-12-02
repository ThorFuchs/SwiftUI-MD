// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Explicitly retained legacy leaf disposition, not a semantic paint claim.
public enum NativeSemanticLeafFallbackReason: Equatable, Sendable {
    case deferredSemanticLeaf
    case legacyTableProfile
}

/// One prepared native block at its original semantic occurrence.
/// No new source nodes, parse, provider requests or view-owned style.
public struct NativeSemanticSequenceBlock: Identifiable {
    public enum Content {
        case paragraph(NativeSemanticParagraphPreparation)
        case heading(NativeSemanticVerticalPreparation)
        case table(NativeSemanticTablePreparation)
        case quote(NativeSemanticQuotePlacement)
        case list(NativeSemanticListPlacement)
        case legacy(NativeMarkdownBlock, reason: NativeSemanticLeafFallbackReason)
    }

    public let block: BlockDisplayProjection
    public var id: PreparedNodeID { block.id }
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let content: Content
}

public struct NativeSemanticSequencePlacement {
    public let id: SemanticBlockSequenceID
    public let parent: SemanticBlockSequenceID?
    public let containerBlockID: PreparedNodeID?
    public let breadcrumbs: [SemanticBlockSequenceID]
    public let availableWidth: Double
    public let blocks: [NativeSemanticSequenceBlock]
}

/// Whole-document preparation. Sequence lookup exposes original prepared
/// values, not a new layout request or a focused-reader feature claim.
public struct NativeSemanticDocumentPreparation {
    public let revision: UUID
    public let selection: SemanticStyleSelection
    public let root: SemanticBlockSequenceID
    private let sequences: [SemanticBlockSequenceID: NativeSemanticSequencePlacement]

    public func sequence(_ id: SemanticBlockSequenceID) -> NativeSemanticSequencePlacement? {
        sequences[id]
    }
}

/// Native orchestration consumes one immutable semantic plan and already
/// admitted host attachments. Preparation failure is atomic; the caller
/// retains its previous reader. No parsing or provider access in this API.
@MainActor
public enum NativeSemanticSequenceRenderer {
    public static func prepare(_ plan: SemanticCompoundCompositionPlan,
        availableWidth: Double,
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:],
        fallbackStyle: NativeMarkdownStyle = .editorial) throws
        -> NativeSemanticDocumentPreparation? {
        // Deliberate RED scaffold. Implement only after observed named RED.
        nil
    }
}

@MainActor
public struct NativeSemanticSequenceView: View {
    public let preparation: NativeSemanticDocumentPreparation

    public init(preparation: NativeSemanticDocumentPreparation) {
        self.preparation = preparation
    }

    public var body: some View { EmptyView() } // RED scaffold
}
