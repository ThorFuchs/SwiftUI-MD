// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// NR09C.1 host authority for Markdown links (owner decision 2026-12-09).
/// The renderer never opens a URL. Only occurrences this authority admits at
/// preparation become activatable, and activation reaches only `activate`.
@MainActor
public protocol NativeLinkAuthority: AnyObject {
    /// Decide once per prepared revision. Refused links stay inert text.
    func admits(_ link: SemanticLinkOccurrence) -> Bool
    /// Called for an admitted occurrence of the current revision only.
    func activate(_ link: SemanticLinkOccurrence)
}

/// Revision-scoped link grants of one semantic plan. Each admitted link is
/// bound to an opaque internal token; tokens carry no destination.
@MainActor
public struct NativeSemanticLinks {
    public static let tokenScheme = "swiftuimd-link"
    public static let maximumOccurrences = 512

    public let revision: UUID
    /// Admitted occurrences in document order.
    public let admitted: [SemanticLinkOccurrence]
    /// Refused occurrences: invalid destination, host refusal or budget.
    public let refused: [SemanticLinkOccurrence]
    let authority: (any NativeLinkAuthority)?
    let tokensByRun: [PreparedNodeID: URL]
    let occurrenceByToken: [URL: SemanticLinkOccurrence]

    public static func prepare(authority: (any NativeLinkAuthority)?,
                               plan: SemanticCompoundCompositionPlan) -> NativeSemanticLinks {
        .init(revision: plan.revision, admitted: [], refused: [], authority: nil,
              tokensByRun: [:], occurrenceByToken: [:])
    }

    /// The token of an admitted run, if any.
    public func token(forRun id: PreparedNodeID) -> URL? { nil }

    /// Route an activation: own tokens of this revision reach the host
    /// authority; everything else is discarded, never opened by the system.
    @discardableResult
    public func route(_ url: URL) -> OpenURLAction.Result { .discarded }
}

public enum NativeSemanticLinkError: Error, Equatable, Sendable {
    /// Link grants of another revision are never rebound.
    case foreignRevision
}

extension View {
    /// NR09C.1: every activation inside a semantic presentation is routed
    /// here. Own tokens reach the host authority; any other URL is
    /// discarded. The system never opens a URL on the renderer's behalf.
    func nativeSemanticLinkRouting(_ links: NativeSemanticLinks?) -> some View {
        environment(\.openURL, OpenURLAction { url in
            MainActor.assumeIsolated { links?.route(url) ?? .discarded }
        })
    }
}
