// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftHighlight
import SwiftUIMDCore

/// Bounded whole-block SwiftHighlight analysis, separate from parse and
/// appearance. An instance owns its grammar registry; no work in view body.
/// Cancellation is cooperative; ICU regex execution has no hard deadline.
public actor CodeHighlightPreparation: CodeHighlightProvider {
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
        CodeHighlightLanguage.explicit(for: code)
    }

    public func prepare(_ document: PreparedDisplayDocument) async throws -> PreparedCodeHighlights {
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
