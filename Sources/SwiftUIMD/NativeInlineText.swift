// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMDCore

/// Explicit Apple-native style inputs. This is not yet the complete semantic
/// Document Style projection. Fonts are SwiftUI values, resolved by the system.
public struct NativeInlineStyle: Equatable {
    public let font: Font
    public let codeFont: Font
    public let foreground: Color
    public let codeForeground: Color
    public let fallbackForeground: Color
    public let referenceForeground: Color

    public init(
        font: Font = .body,
        codeFont: Font = .system(.body, design: .monospaced),
        foreground: Color = .primary,
        codeForeground: Color = .primary,
        fallbackForeground: Color = .secondary,
        referenceForeground: Color = .secondary
    ) {
        self.font = font
        self.codeFont = codeFont
        self.foreground = foreground
        self.codeForeground = codeForeground
        self.fallbackForeground = fallbackForeground
        self.referenceForeground = referenceForeground
    }
}

/// Prepared native text. attributedString is the inert textual fallback,
/// including original image labels; the optional presentation owns the
/// measured attachment runs. Never use it as editable Markdown.
public struct NativeInlineText {
    public let attributedString: AttributedString
    let attachmentPresentation: PreparedAttachmentPresentation?
    let mathPlan: NativeInlineMathPlan?

    init(attributedString: AttributedString, attachmentPresentation: PreparedAttachmentPresentation? = nil,
         mathPlan: NativeInlineMathPlan? = nil) {
        self.attributedString = attributedString
        self.attachmentPresentation = attachmentPresentation
        self.mathPlan = mathPlan
    }

    public var attachmentCount: Int { attachmentPresentation?.attachments.count ?? 0 }
    public var accessibleText: String {
        attachmentPresentation?.accessibleText ?? String(attributedString.characters)
    }
}

@MainActor
public enum NativeInlineTextRenderer {
    public static func prepare(
        _ projection: InlineTextProjection,
        style: NativeInlineStyle = .init()
    ) -> NativeInlineText {
        var result = AttributedString()
        for run in projection.runs {
            result.append(styled(run, style: style))
        }
        return NativeInlineText(attributedString: result,
            mathPlan: NativeInlineMathPlan(projection: projection, style: style))
    }

    /// Bind explicitly prepared art to occurrences in this exact projection.
    /// Only NR06 image slots and actual typed NR07B inline math are admitted.
    /// Missing bindings stay text; unknown or invalid bindings are rejected.
    public static func prepare(
        _ projection: InlineTextProjection,
        style: NativeInlineStyle = .init(),
        attachments: [PreparedNodeID: NativeInlineAttachment]
    ) throws -> NativeInlineText {
        guard !attachments.isEmpty else { return prepare(projection, style: style) }
        guard attachments.count <= 128 else { throw InlineAttachmentBindingError.tooManyOccurrences }

        var fallback = AttributedString()
        var ordinary = AttributedString()
        var text = Text(verbatim: "")
        var accessibility = ""
        var matched = Set<PreparedNodeID>()

        for run in projection.runs {
            let segment = styled(run, style: style)
            fallback.append(segment)
            guard let artifact = attachments[run.id] else {
                ordinary.append(segment)
                accessibility += run.text
                continue
            }
            guard run.role == .imageFallback || (run.role == .mathInline && run.formula != nil) else {
                throw InlineAttachmentBindingError.unsupportedRole(run.id)
            }
            guard matched.insert(run.id).inserted else {
                throw InlineAttachmentBindingError.duplicateOccurrence(run.id)
            }

            // Flush contiguous styled text in one piece, not per glyph.
            if !ordinary.characters.isEmpty {
                text = text + Text(ordinary)
                ordinary = AttributedString()
            }
            let metrics = artifact.metrics
            let reservation = Image(size: CGSize(width: metrics.width, height: metrics.height)) { _ in }
            let placeholder = Text(reservation)
                .baselineOffset(CGFloat(metrics.baselineOffset))
                .customAttribute(AttachmentOccurrenceAttribute(id: run.id))
            text = text + placeholder
            accessibility += artifact.accessibilityLabel
        }

        if !ordinary.characters.isEmpty { text = text + Text(ordinary) }
        for id in attachments.keys where !matched.contains(id) {
            throw InlineAttachmentBindingError.unknownOccurrence(id)
        }
        return NativeInlineText(
            attributedString: fallback,
            attachmentPresentation: .init(text: text, attachments: attachments,
                                          accessibleText: accessibility)
        )
    }

    private static func styled(_ run: InlineDisplayRun, style: NativeInlineStyle) -> AttributedString {
        var segment = AttributedString(run.text)
        var font = run.role == .code || run.role == .rawHTML ? style.codeFont : style.font
        if run.traits.contains(.strong) { font = font.weight(.bold) }
        if run.traits.contains(.emphasis) { font = font.italic() }

        let color: Color
        if run.isFallback {
            color = style.fallbackForeground
        } else if run.link != nil {
            // Metadata is not a link-activation grant.
            color = style.referenceForeground
        } else if run.role == .code {
            color = style.codeForeground
        } else {
            color = style.foreground
        }
        segment.swiftUI.font = font
        segment.swiftUI.foregroundColor = color
        if run.traits.contains(.strikethrough) {
            segment.swiftUI.strikethroughStyle = .single
        }
        return segment
    }
}

/// One native Text layout per inline sequence. No extra layout container,
/// selection, resource loading or parsing in body.
public struct MarkdownInlineView: View {
    public let content: NativeInlineText
    @Environment(\.nativeInlineMathPresentation) private var mathPresentation
    @Environment(\.nativePreparedImages) private var imagePresentation

    public init(content: NativeInlineText) {
        self.content = content
    }

    public var body: some View {
        let resolved = imagePresentation?.inlineText(for: content)
            ?? mathPresentation?.resolvedText(for: content) ?? content
        if let prepared = resolved.attachmentPresentation {
            prepared.text
                .textRenderer(InlineAttachmentTextRenderer(attachments: prepared.attachments))
                .accessibilityLabel(Text(verbatim: prepared.accessibleText))
                .textSelection(.disabled)
        } else {
            Text(resolved.attributedString)
                .textSelection(.disabled)
        }
    }
}
