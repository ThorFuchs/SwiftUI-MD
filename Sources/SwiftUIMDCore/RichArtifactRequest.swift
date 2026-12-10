// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Source identity is exact UTF-8, never Swift String canonical equality.
/// This is a producer input, not a Markdown parser or an occurrence identity.
public struct RichArtifactSource: Sendable, Hashable {
    public let kind: SpecialContentKind
    public let utf8: Data

    public init(kind: SpecialContentKind, source: String) {
        self.kind = kind
        self.utf8 = Data(source.utf8)
    }

    public var source: String { String(decoding: utf8, as: UTF8.self) }

    /// NR10.5 R1: an actual fenced AST code block the admission table
    /// names exactly. No dollar-delimiter recognition, source scanning or
    /// language aliases.
    public init?(code: PreparedCode, admission: SpecialContentAdmission) {
        guard let kind = admission.kind(for: code) else { return nil }
        self.init(kind: kind, source: code.literal)
    }
}

public enum RichArtifactAppearance: String, Sendable, Hashable {
    case light, dark
}

/// Every producer-affecting input of the initial PDF profile. A future
/// native provider must extend its own cache key for font/resource closure.
public struct RichArtifactRequest: Sendable, Hashable {
    public let content: RichArtifactSource
    public let appearance: RichArtifactAppearance
    public let mathPointSize: Double

    public init?(content: RichArtifactSource, appearance: RichArtifactAppearance = .light,
                 mathPointSize: Double = 18) {
        guard !content.utf8.isEmpty, content.utf8.count <= content.kind.utf8Limit,
              mathPointSize.isFinite, (1...128).contains(mathPointSize) else { return nil }
        self.content = content
        self.appearance = appearance
        self.mathPointSize = mathPointSize
    }
}
