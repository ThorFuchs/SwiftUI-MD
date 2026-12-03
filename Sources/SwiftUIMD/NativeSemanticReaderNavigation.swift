// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftUIMDCore

/// Read-only, revision-local navigation. These are not source edit grants,
/// external links, fabricated headings or persistent cross-revision anchors.
public enum NativeSemanticNavigationAction: Equatable, Sendable {
    case enter(SemanticBlockSequenceID)
    case ancestor(SemanticBlockSequenceID)
    case back
}

public struct NativeSemanticNavigationDestination: Identifiable, Equatable, Sendable {
    public let id: SemanticBlockSequenceID
    public let containerBlockID: PreparedNodeID?
    public let title: String
}

/// Atomic visible state: the rendered focus, the original breadcrumbs and
/// the actual immediate child destinations always belong to one input and
/// one navigation generation. Tokens reject late actions, including ABA.
public struct NativeSemanticNavigationSnapshot {
    public let token: UUID
    public let preparation: NativeSemanticFocusedPreparation
    public let breadcrumbs: [NativeSemanticNavigationDestination]
    public let destinations: [NativeSemanticNavigationDestination]
    public var canGoBack: Bool { breadcrumbs.count > 1 }
}

/// The host owns the lifetime of this read-only session. A session binds
/// one immutable plan, explicit width/style and admitted current art map.
/// Construct a new session when any input changes; never reuse old art.
@Observable @MainActor
public final class NativeSemanticReaderNavigation {
    public private(set) var snapshot: NativeSemanticNavigationSnapshot

    public init?(_ plan: SemanticCompoundCompositionPlan, availableWidth: Double,
        attachments: [PreparedNodeID: NativeInlineAttachment] = [:],
        fallbackStyle: NativeMarkdownStyle = .editorial) throws {
        // Deliberate RED scaffold. A failed initialization is atomic.
        return nil
    }

    /// The same action boundary is used by native Buttons and direct hosts.
    /// Invalid or stale actions refuse; an unsuccessful preparation never
    /// replaces the current visible snapshot.
    @discardableResult
    public func perform(_ action: NativeSemanticNavigationAction,
        from token: UUID) throws -> Bool {
        // Deliberate RED scaffold.
        false
    }
}

/// Native interactive chrome for the admitted reader. The surrounding host
/// owns scrolling, document identity and session replacement. No gestures,
/// animation or app-specific navigation stack in this first slice.
@MainActor
public struct NativeSemanticReaderNavigationView: View {
    public let session: NativeSemanticReaderNavigation

    public init(session: NativeSemanticReaderNavigation) {
        self.session = session
    }

    public var body: some View { EmptyView() } // RED scaffold
}
