// SPDX-License-Identifier: Apache-2.0
import Foundation

/// A request for an ordinary structural list marker, not a generated
/// source token, synthetic occurrence ID or already formatted counter.
public struct SemanticOrdinaryMarkerRequest: Equatable, Sendable {
    public let kind: SemanticStyleContract.StyleMarkerKind
    public let typography: SemanticTypographyValue
    public let foreground: SemanticForegroundValue
}

/// A read-only task marker request. V1 has no editable checkbox slot.
/// V2 retains actual checked state and admitted explicit paint/size.
public enum SemanticTaskMarkerRequest: Equatable, Sendable {
    case legacy(checked: Bool)
    case styled(checked: Bool, size: Double,
                foreground: SemanticStyleContract.ResolvedThemeColor,
                surface: SemanticSurfacePaint)
}

public struct SemanticListItemGeometry: Equatable, Sendable {
    public let id: PreparedNodeID
    public let originalMarker: ListDisplayMarker
    public let checked: Bool?
    public let childIDs: [PreparedNodeID]
    public let gapBefore: Double
    public let ordinaryMarker: SemanticOrdinaryMarkerRequest?
    public let taskMarker: SemanticTaskMarkerRequest?
}

public struct SemanticListGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let role: SemanticStyleContract.DocumentStyleRole
    public let tight: Bool
    public let spacing: SemanticLocalBlockSpacing
    public let indent: Double
    public let markerPosition: SemanticStyleContract.StyleMarkerPosition
    public let items: [SemanticListItemGeometry]
}

public struct SemanticQuoteGeometry: Equatable, Sendable {
    public let blockID: PreparedNodeID
    public let childIDs: [PreparedNodeID]
    public let spacing: SemanticLocalBlockSpacing
    public let railWidth: Double
    public let railColor: SemanticStyleContract.ResolvedThemeColor
    public let paddingStart: Double
    public let paddingEnd: Double
    public let paddingBlock: Double
    public let surface: SemanticSurfacePaint
}

/// NR09B.6a RED: immediate logical compound requests only.
/// No recursion through renderer views, counter formatting or placement.
public enum SemanticCompoundGeometry {
    public static func list(_ block: BlockDisplayProjection, context: SemanticRoleContextIndex,
                            selection: SemanticStyleSelection) -> SemanticListGeometry? {
        nil
    }

    public static func quote(_ block: BlockDisplayProjection, context: SemanticRoleContextIndex,
                             selection: SemanticStyleSelection) -> SemanticQuoteGeometry? {
        nil
    }
}
