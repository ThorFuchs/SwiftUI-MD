// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Literal display input from a typed HTML node, not an executable HTML
/// fragment, a synthetic fenced code block or an I/O request.
public struct RawHTMLHighlightSource: Sendable, Equatable {
    public enum Placement: Sendable, Equatable { case block, inline }
    public let id: PreparedNodeID
    public let placement: Placement
    public let source: String
    public static let language = "xml"

    /// RED: independently validate the exact literal and bounded scope runs.
    public func admits(_ value: PreparedCodeHighlight) -> Bool { false }
}

public struct RawHTMLHighlightInventory: Sendable {
    public let revision: UUID
    public let sources: [RawHTMLHighlightSource]
    private let byID: [PreparedNodeID: RawHTMLHighlightSource]

    public func source(for id: PreparedNodeID) -> RawHTMLHighlightSource? { byID[id] }

    /// RED: traverse displayed block and inline occurrences, including table
    /// cells and endnote bodies, not image-alt or opaque custom descendants.
    public static func prepare(_ display: PreparedDisplayDocument) -> Self? {
        nil
    }
}
