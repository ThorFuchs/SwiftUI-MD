// SPDX-License-Identifier: Apache-2.0
import Foundation

/// NR09B.7b.2: one actual rich-artifact occurrence of a semantic plan.
/// Typed inline formulas, display formulas and explicitly named fences only;
/// no dollar scanning, synthetic fences or second grammar.
public struct SemanticRichOccurrence: Sendable, Hashable {
    public enum Placement: Sendable, Hashable { case inline, block }

    public let id: PreparedNodeID
    public let source: RichArtifactSource
    public let placement: Placement
    /// Readable fallback and accessibility label: the delimited formula
    /// fallback, or the exact fence literal.
    public let fallback: String
}

extension SemanticCompoundCompositionPlan {
    /// Document order over the admitted plan: root first, each container's
    /// retained child sequence in place, endnote bodies at the root suffix.
    /// The caller applies its own request budget.
    public var richOccurrences: [SemanticRichOccurrence] {
        var result: [SemanticRichOccurrence] = []
        func inline(_ projection: InlineTextProjection) {
            for run in projection.runs {
                guard let source = run.richSource, let formula = run.formula else { continue }
                result.append(.init(id: run.id, source: source, placement: .inline,
                    fallback: formula.fallback))
            }
        }
        func visit(_ id: SemanticBlockSequenceID) {
            guard let sequence = sequence(id) else { return }
            for entry in sequence.blocks {
                switch entry.content {
                case .quote(_, let child), .endnote(_, let child):
                    visit(child)
                    continue
                case .list(_, let items):
                    items.forEach(visit)
                    continue
                case .leaf:
                    break
                }
                switch entry.block.content {
                case .paragraph(let text), .heading(_, let text):
                    inline(text)
                case .table(let table):
                    for row in table.rows { for cell in row.cells { inline(cell.content) } }
                case .mathDisplay(let formula):
                    result.append(.init(id: entry.id, source: .init(kind: .mathDisplay,
                        source: formula.literal), placement: .block, fallback: formula.fallback))
                case .code(let code):
                    if let source = RichArtifactSource(code: code) {
                        result.append(.init(id: entry.id, source: source, placement: .block,
                            fallback: code.literal))
                    }
                case .thematicBreak, .quote, .list, .deferred:
                    break
                }
            }
        }
        visit(root)
        return result
    }
}
