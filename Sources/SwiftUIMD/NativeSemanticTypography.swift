// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

public enum NativeSemanticFontIssue: Equatable, Sendable {
    case requestedFamilyUnavailable
    case namedFamilySubstituted
    /// A requested weight/slant is not proof of a matching physical face.
    case faceNotVerified
}

public struct NativeSemanticFontResolution {
    public let plan: SemanticNativeFontPlan
    public let font: Font
    /// Non-nil only for the actual named face independently verified and
    /// used by the bridge, never an echoed requested family name.
    public let actualFamily: String?
    public let actualPostScriptName: String?
    public let diagnostics: [NativeSemanticFontIssue]
}

/// Native named-family verification and generic design fallback.
/// NR09B.3b RED scaffolding: no real font resolution yet.
@MainActor
public enum NativeSemanticFontResolver {
    public static func resolve(_ plan: SemanticNativeFontPlan) -> NativeSemanticFontResolution? {
        nil
    }
}

/// One explicit style-specific preparation, not a new document or edit grant.
public struct NativeSemanticTypographyPreparation {
    public let text: NativeInlineText
    public let fonts: [PreparedNodeID: NativeSemanticFontResolution]
    public let selection: SemanticStyleSelection
    public let revision: UUID
}

/// Opt-in inline bridge only. Keep the legacy document renderer unchanged.
/// A foreign/missing occurrence must refuse, and invalid attachment bindings
/// retain the existing explicit binding errors. No parse/resource I/O.
@MainActor
public enum NativeSemanticTypographyRenderer {
    public static func prepare(_ projection: InlineTextProjection,
        context: SemanticRoleContextIndex, selection: SemanticStyleSelection,
        style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
    ) throws -> NativeSemanticTypographyPreparation? {
        nil // Deliberate RED scaffold, not a supported renderer.
    }
}
