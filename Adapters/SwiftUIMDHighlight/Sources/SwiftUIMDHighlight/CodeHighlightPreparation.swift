// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftHighlight
import SwiftUIMDCore

/// One contiguous exact-text run. Empty scopes represent ordinary code.
/// Nonempty scopes preserve the producer's outer-to-inner scope order.
public struct PreparedCodeRun: Sendable {
    public let text: String
    public let scopes: [String]
}

/// No normalization, auto-detection or execution. The source is the literal
/// code block from the prepared Markdown document, not an inferred source slice.
public struct PreparedCodeHighlight: Sendable {
    public let id: PreparedNodeID
    public let source: String
    public let language: String
    public let runs: [PreparedCodeRun]

    public func matches(_ code: PreparedCode) -> Bool {
        source.utf8.elementsEqual(code.literal.utf8)
            && CodeHighlightPreparation.language(for: code) == language
    }
}

public enum CodeHighlightDisposition: Sendable {
    case ready(PreparedCodeHighlight)
    case unsupportedLanguage(String)
    case inputBudgetExceeded
    case outputBudgetExceeded
    case rejected
}

/// Immutable, revision-scoped results. A missing binding leaves ordinary
/// literal code unchanged. The host decides when analysis is requested.
public struct PreparedCodeHighlights: Sendable {
    public let revision: UUID
    public let results: [PreparedNodeID: CodeHighlightDisposition]
    public let attempts: Int
    public let analyzedBytes: Int

    public func highlight(for id: PreparedNodeID, code: PreparedCode) -> PreparedCodeHighlight? {
        guard id.revision == revision, case .ready(let result)? = results[id],
              result.id == id, result.matches(code) else { return nil }
        return result
    }
}

/// Bounded whole-block SwiftHighlight analysis, separate from parse and
/// appearance. An instance owns its grammar registry; no work in view body.
/// Cancellation is cooperative; ICU regex execution has no hard deadline.
public actor CodeHighlightPreparation {
    public static let maximumBlocks = 32
    public static let maximumBlockBytes = 16 * 1024
    public static let maximumBatchBytes = 128 * 1024
    public static let maximumTokensPerBlock = 4096
    public static let maximumBatchRuns = 16384

    private let highlighter = Highlighter()

    public init() {}

    /// Only actual typed code fences with a single explicit language token.
    /// Rich formula/diagram fences and ordinary indented code are excluded.
    public nonisolated static func language(for code: PreparedCode) -> String? {
        guard code.fence != nil, RichArtifactSource(code: code) == nil else { return nil }
        let info = code.info.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !info.isEmpty, info.utf8.count <= 64,
              info.utf8.allSatisfy({ byte in
                  (65...90).contains(byte) || (97...122).contains(byte) ||
                  (48...57).contains(byte) || [45, 43, 35, 95, 46].contains(byte)
              }) else { return nil }
        let language = info.lowercased()
        guard language != "math", language != "mermaid" else { return nil }
        return language
    }

    public func prepare(_ document: PreparedDisplayDocument) throws -> PreparedCodeHighlights {
        try Task.checkCancellation()
        var pending = Array(document.blocks.reversed())
        var results: [PreparedNodeID: CodeHighlightDisposition] = [:]
        var considered = 0
        var attempts = 0
        var bytes = 0
        var runCount = 0
        while let block = pending.popLast() {
            try Task.checkCancellation()
            switch block.content {
            case .quote(let blocks):
                pending.append(contentsOf: blocks.reversed())
            case .list(let list):
                for item in list.items.reversed() {
                    pending.append(contentsOf: item.blocks.reversed())
                }
            case .code(let code):
                guard let language = Self.language(for: code) else { continue }
                guard considered < Self.maximumBlocks else {
                    // Unprocessed occurrences stay literal without allocating
                    // unbounded diagnostic entries.
                    return .init(revision: document.revision, results: results,
                                 attempts: attempts, analyzedBytes: bytes)
                }
                considered += 1
                guard highlighter.hasLanguage(named: language) else {
                    results[block.id] = .unsupportedLanguage(language)
                    continue
                }
                let count = code.literal.utf8.count
                guard count <= Self.maximumBlockBytes,
                      count <= Self.maximumBatchBytes - bytes else {
                    results[block.id] = .inputBudgetExceeded
                    continue
                }
                attempts += 1
                bytes += count
                do {
                    let result = try highlighter.highlightStrict(code.literal, as: language, ignoreIllegals: false)
                    try Task.checkCancellation()
                    guard !result.illegal else {
                        results[block.id] = .rejected
                        continue
                    }
                    guard result.tokens.count <= Self.maximumTokensPerBlock,
                          result.tokens.allSatisfy({ $0.scopes.count <= 32 &&
                              $0.scopes.allSatisfy { $0.utf8.count <= 128 } }) else {
                        results[block.id] = .outputBudgetExceeded
                        continue
                    }
                    try result.validateSource(code.literal)
                    // The producer validates UTF-16 scalar boundaries, not
                    // grapheme boundaries. Split UTF-16 directly, including
                    // all plain gaps, then verify exact UTF-8 conservation.
                    let units = Array(code.literal.utf16)
                    var cursor = 0
                    var runs: [PreparedCodeRun] = []
                    for token in result.tokens {
                        let start = token.range.location
                        let end = start + token.range.length
                        if start > cursor {
                            runs.append(.init(text: String(decoding: units[cursor..<start], as: UTF16.self), scopes: []))
                        }
                        runs.append(.init(text: String(decoding: units[start..<end], as: UTF16.self), scopes: token.scopes))
                        cursor = end
                    }
                    if cursor < units.count {
                        runs.append(.init(text: String(decoding: units[cursor...], as: UTF16.self), scopes: []))
                    }
                    guard runs.map(\.text).joined().utf8.elementsEqual(code.literal.utf8) else {
                        results[block.id] = .rejected
                        continue
                    }
                    guard runs.count <= Self.maximumBatchRuns - runCount else {
                        results[block.id] = .outputBudgetExceeded
                        continue
                    }
                    runCount += runs.count
                    results[block.id] = .ready(.init(id: block.id, source: code.literal,
                                                      language: language, runs: runs))
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    try Task.checkCancellation()
                    results[block.id] = .rejected
                }
            default: break
            }
        }
        try Task.checkCancellation()
        return .init(revision: document.revision, results: results,
                     attempts: attempts, analyzedBytes: bytes)
    }
}
