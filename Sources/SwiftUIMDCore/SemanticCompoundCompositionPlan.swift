// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A direct block entry, not a second parsed tree or an editor anchor.
/// Leaves retain the exact prepared projection for subsequent native
/// preparation; compound geometry is resolved from the original role path.
public struct SemanticCompoundBlockPlan: Identifiable, Sendable {
    public enum Content: Sendable {
        case leaf
        case quote(SemanticQuoteGeometry, sequence: SemanticBlockSequenceID)
        case list(SemanticListGeometry, itemSequences: [SemanticBlockSequenceID])
    }

    public let block: BlockDisplayProjection
    public var id: PreparedNodeID { block.id }
    public let rolePath: [SemanticStyleContract.DocumentStyleRole]
    public let content: Content
}

/// One immediate sequence; nested blocks stay atomic at this level.
/// Local before/after spacing belongs to the individual block renderer.
/// No second inter-block gap or implicit margin collapse is introduced here.
public struct SemanticCompoundSequencePlan: Sendable {
    public let id: SemanticBlockSequenceID
    public let parent: SemanticBlockSequenceID?
    public let containerBlockID: PreparedNodeID?
    public let breadcrumbs: [SemanticBlockSequenceID]
    public let blocks: [SemanticCompoundBlockPlan]
}

/// A snapshot-local, read-only composition plan shared by the root and
/// focused sequence readers. Native layout/attachment preparation is a
/// separate phase. Endnote body composition is not admitted in this slice.
public struct SemanticCompoundCompositionPlan: Sendable {
    public let revision: UUID
    public let root: SemanticBlockSequenceID
    public let selection: SemanticStyleSelection
    public let context: SemanticRoleContextIndex
    private let sequences: [SemanticBlockSequenceID: SemanticCompoundSequencePlan]

    public func sequence(_ id: SemanticBlockSequenceID) -> SemanticCompoundSequencePlan? {
        sequences[id]
    }

    public static func prepare(_ display: PreparedDisplayDocument,
        selection: SemanticStyleSelection) -> Self? {
        guard let index = SemanticBlockSequenceIndex.prepare(display) else { return nil }
        let context = SemanticRoleContextIndex(display)
        var pending: [(id: SemanticBlockSequenceID, parent: SemanticBlockSequenceID?, container: PreparedNodeID?)] =
            [(index.root, nil, nil)]
        var sequences: [SemanticBlockSequenceID: SemanticCompoundSequencePlan] = [:]
        var seenBlocks = Set<PreparedNodeID>()
        while let request = pending.popLast() {
            guard sequences[request.id] == nil,
                  let sequence = index.sequence(request.id),
                  sequence.parent == request.parent,
                  sequence.containerBlockID == request.container,
                  let breadcrumbs = index.breadcrumbs(to: request.id) else { return nil }
            var entries: [SemanticCompoundBlockPlan] = []
            entries.reserveCapacity(sequence.blocks.count)
            for block in sequence.blocks {
                guard block.id.revision == display.revision,
                      seenBlocks.insert(block.id).inserted,
                      index.containingSequence(for: block.id) == sequence.id,
                      let path = context.rolePath(for: block.id) else { return nil }
                let content: SemanticCompoundBlockPlan.Content
                switch block.content {
                case .quote(let children):
                    let childID = SemanticBlockSequenceID.quote(block.id)
                    guard index.childSequences(for: block.id) == [childID],
                          let child = index.sequence(childID),
                          child.blocks.map(\.id) == children.map(\.id),
                          let geometry = SemanticCompoundGeometry.quote(block, context: context, selection: selection)
                    else { return nil }
                    content = .quote(geometry, sequence: childID)
                    pending.append((childID, sequence.id, block.id))
                case .list(let list):
                    let itemIDs = list.items.map { SemanticBlockSequenceID.listItem($0.id) }
                    guard index.childSequences(for: block.id) == itemIDs,
                          let geometry = SemanticCompoundGeometry.list(block, context: context, selection: selection),
                          geometry.items.map(\.id) == list.items.map(\.id) else { return nil }
                    for (item, childID) in zip(list.items, itemIDs) {
                        guard item.id.revision == display.revision,
                              let child = index.sequence(childID),
                              child.blocks.map(\.id) == item.blocks.map(\.id) else { return nil }
                        pending.append((childID, sequence.id, block.id))
                    }
                    content = .list(geometry, itemSequences: itemIDs)
                default:
                    // Endnote bodies remain unadmitted until the context
                    // index covers them. Preserve the visible leaf exactly.
                    content = .leaf
                }
                entries.append(.init(block: block, rolePath: path, content: content))
            }
            sequences[sequence.id] = .init(id: sequence.id, parent: sequence.parent,
                containerBlockID: sequence.containerBlockID, breadcrumbs: breadcrumbs, blocks: entries)
        }
        return .init(revision: display.revision, root: index.root, selection: selection,
            context: context, sequences: sequences)
    }
}
