// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Only formula- or image-containing native text retains this preparation plan.
/// The presentation ID also distinguishes separate native style variants of
/// one semantic revision. It is not a persistent occurrence or artifact ID.
struct NativeInlineMathPlan {
    let identity = UUID()
    let projection: InlineTextProjection
    let style: NativeInlineStyle

    init?(projection: InlineTextProjection, style: NativeInlineStyle) {
        guard projection.runs.contains(where: { $0.richSource != nil || $0.image != nil }) else { return nil }
        self.projection = projection
        self.style = style
    }

    var occurrences: [NativeRichOccurrence] {
        projection.runs.compactMap { run in
            run.richSource.map { .init(id: run.id, source: $0) }
        }
    }

    @MainActor
    func resolve(_ bindings: [PreparedNodeID: NativeRichResolution]) -> NativeInlineText? {
        var attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
        for run in projection.runs {
            guard let source = run.richSource, let formula = run.formula,
                  case .ready(let artwork)? = bindings[run.id],
                  artwork.request.content == source,
                  let attachment = try? artwork.inlineAttachment(label: formula.fallback) else { continue }
            attachments[run.id] = attachment
        }
        guard !attachments.isEmpty else { return nil }
        return try? NativeInlineTextRenderer.prepare(projection, style: style, attachments: attachments)
    }
}

/// Immutable set of already prepared inline replacements. View bodies only
/// select a value; they never parse or rebuild a Text from an artifact map.
@MainActor
public final class NativeInlineMathPresentation {
    let identity = UUID()
    private let texts: [UUID: NativeInlineText]
    private let attachmentsByOccurrence: [PreparedNodeID: NativeInlineAttachment]
    private let attachmentRevision: UUID?

    init(texts: [UUID: NativeInlineText]) {
        self.texts = texts
        var attachments: [PreparedNodeID: NativeInlineAttachment] = [:]
        var duplicates = Set<PreparedNodeID>()
        for text in texts.values {
            for (id, attachment) in text.attachmentPresentation?.attachments ?? [:] {
                guard !duplicates.contains(id) else { continue }
                if attachments[id] == nil {
                    attachments[id] = attachment
                } else {
                    attachments[id] = nil
                    duplicates.insert(id)
                }
            }
        }
        let revisions = Set(attachments.keys.map(\.revision))
        self.attachmentRevision = revisions.count == 1 ? revisions.first : nil
        self.attachmentsByOccurrence = attachments
    }

    /// Return only a completed math attachment for this exact revision-scoped occurrence.
    func attachment(for id: PreparedNodeID) -> NativeInlineAttachment? {
        guard id.revision == attachmentRevision else { return nil }
        return attachmentsByOccurrence[id]
    }

    public func resolvedText(for content: NativeInlineText) -> NativeInlineText {
        guard let plan = content.mathPlan else { return content }
        return texts[plan.identity] ?? content
    }
}

extension NativeMarkdownDocument {
    var richInlinePlans: [NativeInlineMathPlan] {
        var pending = Array(blocks.reversed())
        var plans: [NativeInlineMathPlan] = []
        while let block = pending.popLast() {
            switch block.content {
            case .paragraph(let text), .heading(_, let text):
                if let plan = text.mathPlan { plans.append(plan) }
            case .quote(let quote):
                pending.append(contentsOf: quote.placements.reversed().map(\.block))
            case .list(let list):
                for item in list.items.reversed() {
                    pending.append(contentsOf: item.placements.reversed().map(\.block))
                }
            case .table(let table):
                for row in table.rows {
                    for cell in row.cells {
                        if let plan = cell.text.mathPlan { plans.append(plan) }
                    }
                }
            default: break // deferred footnote math remains outside this profile
            }
        }
        return plans
    }

    /// Explicit host path; call outside body with one admitted request context.
    /// Unknown revision/occurrence IDs or wrong source/kind cannot bind.
    @MainActor
    public func prepareInlineMath(bindings: [PreparedNodeID: NativeRichResolution]) -> NativeInlineMathPresentation {
        var texts: [UUID: NativeInlineText] = [:]
        for plan in richInlinePlans {
            if let text = plan.resolve(bindings) { texts[plan.identity] = text }
        }
        return NativeInlineMathPresentation(texts: texts)
    }
}

private struct NativeInlineMathPresentationKey: EnvironmentKey {
    static let defaultValue: NativeInlineMathPresentation? = nil
}

extension EnvironmentValues {
    var nativeInlineMathPresentation: NativeInlineMathPresentation? {
        get { self[NativeInlineMathPresentationKey.self] }
        set { self[NativeInlineMathPresentationKey.self] = newValue }
    }
}

extension View {
    /// Supply prepared, style-specific inline replacements to a native document.
    public func nativeRichInlineMath(_ presentation: NativeInlineMathPresentation?) -> some View {
        environment(\.nativeInlineMathPresentation, presentation)
    }
}
