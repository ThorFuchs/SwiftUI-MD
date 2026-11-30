// SPDX-License-Identifier: Apache-2.0
import Foundation

public enum SemanticParagraphAlignmentSource: Equatable, Sendable {
    case baseline
    case role(SemanticStyleContract.DocumentStyleRole)
}

public enum SemanticParagraphIndentSource: Equatable, Sendable {
    case baseline
    case paragraph
    case directListParagraph
}

/// Logical alignment is direction-relative. Table source alignment
/// remains physical and is owned by the table projection.
public struct SemanticParagraphHorizontalGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let alignment: SemanticStyleContract.StyleAlignment
    public let alignmentSource: SemanticParagraphAlignmentSource
    public let firstLineIndent: Double
    public let indentSource: SemanticParagraphIndentSource
}

public enum SemanticParagraphHorizontalProjection {
    /// B.6b.3 RED. No native alignment/indentation or new parser.
    public static func prepare(_ block: BlockDisplayProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection) -> SemanticParagraphHorizontalGeometry? {
        nil
    }
}
