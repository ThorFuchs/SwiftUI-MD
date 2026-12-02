// SPDX-License-Identifier: Apache-2.0
import Foundation
import Observation
import SwiftUI
import SwiftUIMDCore

public struct NativeStandaloneImage {
    public let image: NativeRasterImage
    public let label: String
}

/// Native replacements tied to the exact native text preparation identity.
/// An inline replacement contains BOTH admitted images and existing math
/// attachments; one provider must never erase the other's measured runs.
@MainActor
public final class NativeDocumentImagePresentation {
    private let inline: [UUID: NativeInlineText]
    private let standalone: [UUID: NativeStandaloneImage]

    init(inline: [UUID: NativeInlineText], standalone: [UUID: NativeStandaloneImage]) {
        self.inline = inline
        self.standalone = standalone
    }

    public var inlineSequenceCount: Int { inline.count }
    public var standaloneCount: Int { standalone.count }

    public func inlineText(for content: NativeInlineText) -> NativeInlineText? {
        guard let plan = content.mathPlan else { return nil }
        return inline[plan.identity]
    }

    public func standaloneImage(for content: NativeInlineText) -> NativeStandaloneImage? {
        guard let plan = content.mathPlan else { return nil }
        return standalone[plan.identity]
    }
}

extension NativeMarkdownDocument {
    /// Host-prepared immutable catalog + optional current math presentation.
    /// No image decode or URL lookup here. Traverse already prepared blocks,
    /// including headings, lists, quotes and actual table cells in source order.
    /// Only a single image in a paragraph is promoted to a responsive block;
    /// everything else uses the bounded NR06 TextRenderer reservation.
    @MainActor
    public func prepareImages(resources: NativeImageResources,
                              math: NativeInlineMathPresentation? = nil) -> NativeDocumentImagePresentation {
        guard resources.matches(self) else { return .init(inline: [:], standalone: [:]) }
        var pending = Array(blocks.reversed())
        var inline: [UUID: NativeInlineText] = [:]
        var standalone: [UUID: NativeStandaloneImage] = [:]
        var considered = 0
        // All inline sequences share the same attempt budget and rebind path.
        func prepareInline(_ text: NativeInlineText, paragraph: Bool) {
            guard considered < 32, let plan = text.mathPlan else { return }
            let mathText = math?.resolvedText(for: text) ?? text
            var attachments = mathText.attachmentPresentation?.attachments ?? [:]
            var added = false
            for run in plan.projection.runs {
                guard run.role == .imageFallback, let reference = run.image else { continue }
                guard considered < 32 else { break }
                considered += 1
                guard let image = resources.image(for: reference) else { continue }
                if paragraph && plan.projection.runs.count == 1 && run.link == nil {
                    standalone[plan.identity] = .init(image: image, label: reference.accessibilityLabel)
                } else if let attachment = image.attachment(label: reference.accessibilityLabel) {
                    attachments[run.id] = attachment
                    added = true
                }
            }
            if added, let resolved = try? NativeInlineTextRenderer.prepare(
                plan.projection, style: plan.style, attachments: attachments) {
                inline[plan.identity] = resolved
            }
        }
        while let block = pending.popLast(), considered < 32 {
            switch block.content {
            case .paragraph(let value):
                prepareInline(value, paragraph: true)
            case .heading(_, let value):
                prepareInline(value, paragraph: false)
            case .quote(let quote):
                pending.append(contentsOf: quote.placements.reversed().map(\.block))
            case .list(let list):
                for item in list.items.reversed() {
                    pending.append(contentsOf: item.placements.reversed().map(\.block))
                }
            case .table(let table):
                // A cell is an inline sequence, never a standalone image block.
                for row in table.rows {
                    guard considered < 32 else { break }
                    for cell in row.cells {
                        guard considered < 32 else { break }
                        prepareInline(cell.text, paragraph: false)
                    }
                }
            default:
                continue
            }
        }
        return .init(inline: inline, standalone: standalone)
    }
}

private struct NativeImageResourcesKey: EnvironmentKey {
    static let defaultValue: NativeImageResources? = nil
}
private struct NativePreparedImagesKey: EnvironmentKey {
    static let defaultValue: NativeDocumentImagePresentation? = nil
}

extension EnvironmentValues {
    var nativeImageResources: NativeImageResources? {
        get { self[NativeImageResourcesKey.self] }
        set { self[NativeImageResourcesKey.self] = newValue }
    }
    var nativePreparedImages: NativeDocumentImagePresentation? {
        get { self[NativePreparedImagesKey.self] }
        set { self[NativePreparedImagesKey.self] = newValue }
    }
}

extension View {
    /// Opt in to a host-owned catalog for one exact source. Omitting it
    /// preserves literal image labels; no default resource authority.
    public func nativeImageResources(_ resources: NativeImageResources?) -> some View {
        environment(\.nativeImageResources, resources)
    }

    /// Explicit prepared-document/standalone-block path.
    public func nativePreparedImages(_ presentation: NativeDocumentImagePresentation?) -> some View {
        environment(\.nativePreparedImages, presentation)
    }
}

struct NativeImagePresentationIdentity: Equatable {
    let document: UUID
    let catalog: UUID
    let math: UUID?
}

@Observable @MainActor
final class NativeImagePresentationSession {
    private var current: NativeImagePresentationIdentity?
    private var value: NativeDocumentImagePresentation?

    func presentation(for key: NativeImagePresentationIdentity) -> NativeDocumentImagePresentation? {
        current == key ? value : nil
    }

    func prepare(_ key: NativeImagePresentationIdentity, document: NativeMarkdownDocument,
                 resources: NativeImageResources, math: NativeInlineMathPresentation?) {
        guard !Task.isCancelled,
              key.document == document.highlightIdentity,
              key.catalog == resources.identity, key.math == math?.identity else { return }
        if current == key { return }
        let prepared = document.prepareImages(resources: resources, math: math)
        guard !Task.isCancelled else { return }
        value = prepared
        current = key
    }
}

/// Rebuild only prepared image-containing sequences after catalog, document
/// or math publication changes. View bodies select immutable replacements.
/// If the current identity is not ready, math and literal image fallbacks
/// remain visible; old image/combined presentations cannot leak through.
@MainActor
struct NativeImageResolvedContent<Content: View>: View {
    let document: NativeMarkdownDocument
    @ViewBuilder let content: () -> Content
    @Environment(\.nativeImageResources) private var resources
    @Environment(\.nativeInlineMathPresentation) private var math
    @State private var session = NativeImagePresentationSession()

    var body: some View {
        if let resources {
            let key = NativeImagePresentationIdentity(document: document.highlightIdentity,
                catalog: resources.identity, math: math?.identity)
            content()
                .nativePreparedImages(session.presentation(for: key))
                .task(id: key) {
                    session.prepare(key, document: document, resources: resources, math: math)
                }
        } else {
            content()
        }
    }
}
