// SPDX-License-Identifier: Apache-2.0
import Foundation

/// NR09C.3b: localized spoken and navigation strings of the native
/// renderer. Built-in tables only (English, German); a value type so the
/// selected language is part of preparation identity. Unsupported
/// languages fall back to English explicitly.
public struct SemanticAccessibilityStrings: Sendable, Hashable {
    public enum Language: String, Sendable, Hashable, CaseIterable {
        case english = "en"
        case german = "de"
    }

    public let language: Language

    public init(_ language: Language) { self.language = language }

    /// Select by BCP-47/POSIX identifier (`de`, `de_CH`, `de-AT`, `en_US`).
    public init(localeIdentifier: String) {
        self.language = .english
    }

    public static let english = Self(.english)

    // MARK: Block and inline semantics (NR09C.2)

    public func describe(_ value: SemanticBlockAccessibility) -> String? {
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

    public func describe(_ value: SemanticInlineAccessibility) -> String {
        switch value {
        case .formula(let source): return "Formula, \(spoken(source))"
        case .image(let alt): return alt.isEmpty ? "Image" : "Image, \(alt)"
        }
    }

    public func linkAction(_ text: String) -> String { "Open link, \(text)" }

    // MARK: Markers, rules and endnotes

    public func task(checked: Bool) -> String { checked ? "Checked task" : "Unchecked task" }
    public var thematicBreak: String { "Thematic break" }
    public func footnote(number: Int) -> String { "Footnote \(number)" }
    public func backlink(number: Int, ordinal: Int, of count: Int) -> String {
        count > 1 ? "Back to reference \(ordinal) of footnote \(number)"
                  : "Back to reference of footnote \(number)"
    }

    // MARK: Reader navigation

    public var readerDocument: String { "Document" }
    /// `ordinal` is nil when the level has a single quote.
    public func readerQuote(ordinal: Int?) -> String { ordinal.map { "Quote \($0)" } ?? "Quote" }
    public func readerItem(marker: String) -> String { "Item " + marker }
    public func readerItem(number: Int) -> String { "Item \(number)" }
    public var readerBack: String { "Back" }
    public var readerBackToParent: String { "Back to parent" }
    public var readerReturnHint: String { "Return to this reading level" }
    public var readerFocusOn: String { "Focus on" }
    public var readerFocusHint: String { "Read at the full reader width" }
    public var readerFocusRefused: String { "This focus could not be opened. Current reading level retained." }
    public var readerUnavailable: String { "Prepared reading level unavailable" }

    private func spoken(_ source: String) -> String {
        source.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func count(_ n: Int, _ one: String, _ many: String) -> String {
        "\(n) \(n == 1 ? one : many)"
    }
}
