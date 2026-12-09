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
    /// A display formula; the spoken text is its exact source literal.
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
        ""
    }

    public static func describe(_ value: SemanticInlineAccessibility) -> String {
        ""
    }

    /// Name of the accessibility action that activates an admitted link.
    public static func linkAction(_ text: String) -> String {
        ""
    }
}

extension SemanticCompoundCompositionPlan {
    /// Every block with block-level semantics, keyed by block id.
    public var blockAccessibility: [PreparedNodeID: SemanticBlockAccessibility] { [:] }

    /// Inline formula and image runs, keyed by run id.
    public var inlineAccessibility: [PreparedNodeID: SemanticInlineAccessibility] { [:] }
}
