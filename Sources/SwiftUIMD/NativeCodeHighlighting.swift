// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Scope styling independent of the tokenizer and Markdown document.
public struct NativeCodeScopeStyle: Equatable {
    public var color: Color?
    public var bold: Bool
    public var italic: Bool

    public init(color: Color? = nil, bold: Bool = false, italic: Bool = false) {
        self.color = color
        self.bold = bold
        self.italic = italic
    }
}

/// Explicit syntax palette. The host's document style remains responsible
/// for code font, spacing and wrapping. These two starter palettes are not
/// yet the full NR09 semantic Document Style projection.
public struct NativeCodeTheme: Equatable {
    public var foreground: Color
    public var background: Color
    public var scopes: [String: NativeCodeScopeStyle]

    public init(foreground: Color, background: Color, scopes: [String: NativeCodeScopeStyle]) {
        self.foreground = foreground
        self.background = background
        self.scopes = scopes
    }

    /// Most specific innermost scope, then dot ancestors, then outer scopes.
    public func style(for scopes: [String]) -> NativeCodeScopeStyle? {
        for scope in scopes.reversed() {
            var candidate = scope[...]
            while !candidate.isEmpty {
                if let result = self.scopes[String(candidate)] { return result }
                guard let dot = candidate.lastIndex(of: ".") else { break }
                candidate = candidate[..<dot]
            }
        }
        return nil
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    public static var light: Self {
        .init(foreground: rgb(31, 35, 40), background: rgb(246, 248, 250), scopes: [
            "keyword": .init(color: rgb(164, 14, 52)),
            "built_in": .init(color: rgb(97, 53, 150)),
            "type": .init(color: rgb(97, 53, 150)),
            "title": .init(color: rgb(97, 53, 150)),
            "string": .init(color: rgb(10, 48, 105)),
            "number": .init(color: rgb(5, 80, 174)),
            "literal": .init(color: rgb(5, 80, 174)),
            "comment": .init(color: rgb(87, 96, 106), italic: true),
            "meta": .init(color: rgb(149, 56, 0)),
            "attr": .init(color: rgb(5, 80, 174)),
            "variable.language": .init(color: rgb(164, 14, 52)),
            "strong": .init(bold: true),
            "emphasis": .init(italic: true),
        ])
    }

    public static var dark: Self {
        .init(foreground: rgb(230, 237, 243), background: rgb(22, 27, 34), scopes: [
            "keyword": .init(color: rgb(255, 123, 114)),
            "built_in": .init(color: rgb(210, 168, 255)),
            "type": .init(color: rgb(210, 168, 255)),
            "title": .init(color: rgb(210, 168, 255)),
            "string": .init(color: rgb(165, 214, 255)),
            "number": .init(color: rgb(121, 192, 255)),
            "literal": .init(color: rgb(121, 192, 255)),
            "comment": .init(color: rgb(150, 160, 170), italic: true),
            "meta": .init(color: rgb(255, 166, 87)),
            "attr": .init(color: rgb(121, 192, 255)),
            "variable.language": .init(color: rgb(255, 123, 114)),
            "strong": .init(bold: true),
            "emphasis": .init(italic: true),
        ])
    }
}

/// Opt-in dependency injection. Retain the provider instance across updates.
public struct NativeCodeHighlightOptions {
    public let provider: any CodeHighlightProvider
    public let light: NativeCodeTheme
    public let dark: NativeCodeTheme

    public init(provider: any CodeHighlightProvider,
                light: NativeCodeTheme = .light, dark: NativeCodeTheme = .dark) {
        self.provider = provider
        self.light = light
        self.dark = dark
    }
}

public struct NativeHighlightedCode {
    public let attributedString: AttributedString
    public let foreground: Color
    public let background: Color
}

/// Immutable style-specific prepared replacements. A block's private native
/// preparation identity also protects against cross-style/revision publication.
@MainActor
public final class NativeCodeHighlightPresentation {
    private let values: [UUID: NativeHighlightedCode]

    init(values: [UUID: NativeHighlightedCode]) {
        self.values = values
    }

    public var count: Int { values.count }

    public func highlightedCode(for code: NativeCodeBlock) -> NativeHighlightedCode? {
        values[code.highlightIdentity]
    }
}

extension NativeMarkdownDocument {
    /// Only actual code blocks in the existing native hierarchy are eligible.
    private var highlightCandidates: [(PreparedNodeID, NativeCodeBlock)] {
        var pending = Array(blocks.reversed())
        var result: [(PreparedNodeID, NativeCodeBlock)] = []
        while let block = pending.popLast(), result.count < 32 {
            switch block.content {
            case .code(let code):
                if CodeHighlightLanguage.explicit(for: code.preparedCode) != nil {
                    result.append((block.id, code))
                }
            case .quote(let quote):
                pending.append(contentsOf: quote.placements.reversed().map(\.block))
            case .list(let list):
                for item in list.items.reversed() {
                    pending.append(contentsOf: item.placements.reversed().map(\.block))
                }
            default: break
            }
        }
        return result
    }

    /// Revalidate a host-supplied carrier before retaining it in a session or
    /// preparing native Text. Unknown IDs, wrong source/role/language, and
    /// oversized output are not admitted. This is not a producer sandbox.
    func admittedHighlights(_ highlights: PreparedCodeHighlights) -> PreparedCodeHighlights? {
        guard highlights.revision == revision, highlights.results.count <= 32,
              (0...32).contains(highlights.attempts),
              (0...(128 * 1024)).contains(highlights.analyzedBytes) else { return nil }
        var results: [PreparedNodeID: CodeHighlightDisposition] = [:]
        var bytes = 0
        var runs = 0
        for (id, code) in highlightCandidates {
            guard let value = highlights.highlight(for: id, code: code.preparedCode),
                  value.source.utf8.count <= 128 * 1024 - bytes,
                  value.runs.count <= 16384 - runs else { continue }
            bytes += value.source.utf8.count
            runs += value.runs.count
            results[id] = .ready(value)
        }
        return .init(revision: revision, results: results, attempts: highlights.attempts,
                     analyzedBytes: highlights.analyzedBytes)
    }

    /// Explicit host path: prepare style-specific code outside view body.
    /// The producer's complete exact source and the original code font survive
    /// the native conversion, or the literal fallback is used.
    @MainActor
    public func prepareCodeHighlights(_ highlights: PreparedCodeHighlights,
                                      theme: NativeCodeTheme) -> NativeCodeHighlightPresentation {
        guard let admitted = admittedHighlights(highlights) else {
            return .init(values: [:])
        }
        var values: [UUID: NativeHighlightedCode] = [:]
        for (id, code) in highlightCandidates {
            guard let value = admitted.highlight(for: id, code: code.preparedCode) else { continue }
            var text = AttributedString()
            for run in value.runs {
                var segment = AttributedString(run.text)
                let scope = theme.style(for: run.scopes)
                var font = code.font
                if scope?.bold == true { font = font.weight(.bold) }
                if scope?.italic == true { font = font.italic() }
                segment.swiftUI.font = font
                segment.swiftUI.foregroundColor = scope?.color ?? theme.foreground
                text.append(segment)
            }
            guard String(text.characters).utf8.elementsEqual(code.literal.utf8) else { continue }
            values[code.highlightIdentity] = .init(attributedString: text,
                foreground: theme.foreground, background: theme.background)
        }
        return .init(values: values)
    }
}

private struct NativeCodeHighlightPresentationKey: EnvironmentKey {
    static let defaultValue: NativeCodeHighlightPresentation? = nil
}

extension EnvironmentValues {
    var nativeCodeHighlightPresentation: NativeCodeHighlightPresentation? {
        get { self[NativeCodeHighlightPresentationKey.self] }
        set { self[NativeCodeHighlightPresentationKey.self] = newValue }
    }
}

extension View {
    /// Apply already prepared native highlights to matching code occurrences.
    public func nativeCodeHighlights(_ presentation: NativeCodeHighlightPresentation?) -> some View {
        environment(\.nativeCodeHighlightPresentation, presentation)
    }
}
