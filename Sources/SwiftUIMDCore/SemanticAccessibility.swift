// SPDX-License-Identifier: Apache-2.0
import Foundation

/// NR09C.2: block-level accessibility semantics derived from the typed plan
/// at preparation. Never inferred from paint, geometry or rendered glyphs.
public enum SemanticBlockAccessibility: Sendable, Hashable {
    /// ATX/setext heading level 1...6.
    case heading(level: Int)
    /// A list container; task counts only for actual GFM task items.
    case list(ordered: Bool, items: Int, checkedTasks: Int, uncheckedTasks: Int)
    /// Backend table geometry: rows include header rows.
    case table(rows: Int, columns: Int, headerRows: Int)
    /// A display formula with its exact source literal (spoken trimmed).
    case displayFormula(source: String)
}

/// NR09C.2: inline accessibility of attachment-capable runs.
public enum SemanticInlineAccessibility: Sendable, Hashable {
    case formula(source: String)
    /// Alt text; empty when the author gave none (announced as "Image").
    case image(alt: String)
}

/// English spoken strings, kept in one place. NR09C.3 localizes them.
public enum SemanticAccessibilityText {
    public static func describe(_ value: SemanticBlockAccessibility) -> String? {
        switch value {
        case .heading:
            // The header trait and level carry it; the text is the label.
            return nil
        case .list(let ordered, let items, let checked, let unchecked):
            var text = "\(ordered ? "Numbered list" : "List"), \(count(items, "item", "items"))"
            let tasks = checked + unchecked
            if tasks > 0 { text += ", \(checked) of \(tasks) tasks done" }
            return text
        case .table(let rows, let columns, _):
            return "Table, \(count(rows, "row", "rows")), \(count(columns, "column", "columns"))"
        case .displayFormula(let source):
            return "Formula, \(spoken(source))"
        }
    }

    public static func describe(_ value: SemanticInlineAccessibility) -> String {
        switch value {
        case .formula(let source): return "Formula, \(spoken(source))"
        case .image(let alt): return alt.isEmpty ? "Image" : "Image, \(alt)"
        }
    }

    /// Name of the accessibility action that activates an admitted link.
    public static func linkAction(_ text: String) -> String {
        "Open link, \(text)"
    }

    /// NR09C.3: backlink from endnote `number` to its `ordinal`-th reference.
    public static func backlink(number: Int, ordinal: Int, of count: Int) -> String {
        count > 1 ? "Back to reference \(ordinal) of footnote \(number)"
                  : "Back to reference of footnote \(number)"
    }

    private static func spoken(_ source: String) -> String {
        source.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }
}

extension SemanticCompoundCompositionPlan {
    /// Every entry in document order, containers before their children.
    private func forEachEntryInDocumentOrder(_ body: (SemanticCompoundBlockPlan) -> Void) {
        func visit(_ id: SemanticBlockSequenceID) {
            guard let sequence = sequence(id) else { return }
            for entry in sequence.blocks {
                body(entry)
                switch entry.content {
                case .quote(_, let child), .endnote(_, let child): visit(child)
                case .list(_, let items): items.forEach(visit)
                case .leaf: break
                }
            }
        }
        visit(root)
    }

    /// Every block with block-level semantics, keyed by block id.
    public var blockAccessibility: [PreparedNodeID: SemanticBlockAccessibility] {
        var result: [PreparedNodeID: SemanticBlockAccessibility] = [:]
        forEachEntryInDocumentOrder { entry in
            switch entry.block.content {
            case .heading(let level, _):
                result[entry.id] = .heading(level: level)
            case .list(let list):
                let ordered: Bool
                switch list.style {
                case .bullet: ordered = false
                case .ordered: ordered = true
                }
                result[entry.id] = .list(ordered: ordered, items: list.items.count,
                    checkedTasks: list.items.filter { $0.checked == true }.count,
                    uncheckedTasks: list.items.filter { $0.checked == false }.count)
            case .table(let table):
                result[entry.id] = .table(rows: table.rows.count,
                    columns: table.rows.map(\.cells.count).max() ?? table.alignments.count,
                    headerRows: table.rows.filter(\.isHeader).count)
            case .mathDisplay(let formula):
                result[entry.id] = .displayFormula(source: formula.literal)
            default:
                break
            }
        }
        return result
    }

    /// Inline formula and image runs, keyed by run id.
    public var inlineAccessibility: [PreparedNodeID: SemanticInlineAccessibility] {
        var result: [PreparedNodeID: SemanticInlineAccessibility] = [:]
        func inline(_ projection: InlineTextProjection) {
            for run in projection.runs {
                if run.role == .mathInline, let formula = run.formula {
                    result[run.id] = .formula(source: formula.literal)
                } else if run.role == .imageFallback, let image = run.image {
                    result[run.id] = .image(alt: image.altText)
                }
            }
        }
        forEachLeafInDocumentOrder { entry in
            switch entry.block.content {
            case .paragraph(let text), .heading(_, let text): inline(text)
            case .table(let table):
                for row in table.rows { for cell in row.cells { inline(cell.content) } }
            default: break
            }
        }
        return result
    }
}
