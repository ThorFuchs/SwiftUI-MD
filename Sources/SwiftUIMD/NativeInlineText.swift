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

/// A prebuilt, read-only native text value. A host prepares again when
/// the inline sequence, parser profile, or explicit style changes.
public struct NativeInlineText {
    public let attributedString: AttributedString
}

/// Native presentation is assembled from existing typed runs, not from
/// Foundation Markdown parsing, HTML, XML, or individual word-sized views.
@MainActor
public enum NativeInlineTextRenderer {
    public static func prepare(
        _ projection: InlineTextProjection,
        style: NativeInlineStyle = .init()
    ) -> NativeInlineText {
        var result = AttributedString()
        for run in projection.runs {
            var segment = AttributedString(run.text)
            var font = run.role == .code || run.role == .rawHTML ? style.codeFont : style.font
            if run.traits.contains(.strong) { font = font.weight(.bold) }
            if run.traits.contains(.emphasis) { font = font.italic() }

            let color: Color
            if run.isFallback {
                color = style.fallbackForeground
            } else if run.link != nil {
                // Parsed URL metadata is not an interaction grant. Do not
                // install Foundation's clickable link attribute in NR02.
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
            result.append(segment)
        }
        return NativeInlineText(attributedString: result)
    }
}

/// Exactly one native Text for a complete prepared inline sequence.
/// SwiftUI owns shaping, wrapping, bidi layout and line geometry.
/// No custom text selection, attachments or link activation in this slice.
public struct MarkdownInlineView: View {
    public let content: NativeInlineText

    public init(content: NativeInlineText) {
        self.content = content
    }

    public var body: some View {
        Text(content.attributedString)
            .textSelection(.disabled)
    }
}
