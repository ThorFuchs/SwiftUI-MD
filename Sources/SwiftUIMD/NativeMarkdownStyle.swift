// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

/// Explicit H1–H6 typography; document styles are resolved by the host.
public struct NativeHeadingStyles: Equatable {
    public let h1: NativeInlineStyle
    public let h2: NativeInlineStyle
    public let h3: NativeInlineStyle
    public let h4: NativeInlineStyle
    public let h5: NativeInlineStyle
    public let h6: NativeInlineStyle

    public init(h1: NativeInlineStyle, h2: NativeInlineStyle, h3: NativeInlineStyle,
                h4: NativeInlineStyle, h5: NativeInlineStyle, h6: NativeInlineStyle) {
        self.h1 = h1
        self.h2 = h2
        self.h3 = h3
        self.h4 = h4
        self.h5 = h5
        self.h6 = h6
    }

    public static var editorial: Self { make(design: .serif) }
    public static var system: Self { make(design: .default) }

    private static func make(design: Font.Design) -> Self {
        func heading(_ size: CGFloat) -> NativeInlineStyle {
            .init(font: .system(size: size, weight: .semibold, design: design),
                  codeFont: .system(size: size * 0.86, design: .monospaced))
        }
        return .init(h1: heading(34), h2: heading(28), h3: heading(23),
                     h4: heading(20), h5: heading(18), h6: heading(16))
    }

    func style(for level: Int) -> NativeInlineStyle {
        // NR01 admits exactly heading levels 1...6.
        switch level {
        case 1: h1
        case 2: h2
        case 3: h3
        case 4: h4
        case 5: h5
        default: h6
        }
    }
}

public struct NativeBlockSpacings: Sendable, Equatable {
    public let paragraph: BlockSpacing
    public let heading: BlockSpacing
    public let code: BlockSpacing
    public let rule: BlockSpacing
    public let deferred: BlockSpacing
    public let quote: BlockSpacing
    public let list: BlockSpacing
    public let table: BlockSpacing

    public init(paragraph: BlockSpacing, heading: BlockSpacing, code: BlockSpacing,
                rule: BlockSpacing, deferred: BlockSpacing,
                quote: BlockSpacing = .init(before: 8, after: 12)!,
                list: BlockSpacing = .init(before: 4, after: 12)!,
                table: BlockSpacing = .init(before: 12, after: 16)!) {
        self.paragraph = paragraph
        self.heading = heading
        self.code = code
        self.rule = rule
        self.deferred = deferred
        self.quote = quote
        self.list = list
        self.table = table
    }

    public static let standard = Self(
        paragraph: .init(before: 0, after: 12)!,
        heading: .init(before: 24, after: 10)!,
        code: .init(before: 8, after: 16)!,
        rule: .init(before: 20, after: 20)!,
        deferred: .init(before: 8, after: 16)!
    )
}

/// Bounded native style, not the full View Markdown style model.
public struct NativeMarkdownStyle: Equatable {
    public var paragraph: NativeInlineStyle
    public var headings: NativeHeadingStyles
    public var codeFont: Font
    public var codeForeground: Color
    public var codeBackground: Color
    public var ruleForeground: Color
    public var fallbackForeground: Color
    public var fallbackBackground: Color
    public var spacings: NativeBlockSpacings
    public var spacingPolicy: BlockSpacingPolicy
    public var compounds: NativeCompoundStyle

    public init(
        paragraph: NativeInlineStyle = .init(font: .system(size: 19, design: .serif),
                                              codeFont: .system(size: 17, design: .monospaced)),
        headings: NativeHeadingStyles = .editorial,
        codeFont: Font = .system(size: 15, design: .monospaced),
        codeForeground: Color = .primary,
        codeBackground: Color = Color.secondary.opacity(0.10),
        ruleForeground: Color = Color.secondary.opacity(0.40),
        fallbackForeground: Color = .secondary,
        fallbackBackground: Color = Color.secondary.opacity(0.08),
        spacings: NativeBlockSpacings = .standard,
        spacingPolicy: BlockSpacingPolicy = .collapsed,
        compounds: NativeCompoundStyle = .init()
    ) {
        self.paragraph = paragraph
        self.headings = headings
        self.codeFont = codeFont
        self.codeForeground = codeForeground
        self.codeBackground = codeBackground
        self.ruleForeground = ruleForeground
        self.fallbackForeground = fallbackForeground
        self.fallbackBackground = fallbackBackground
        self.spacings = spacings
        self.spacingPolicy = spacingPolicy
        self.compounds = compounds
    }

    public static var editorial: Self { .init() }
    public static var system: Self {
        .init(paragraph: .init(font: .system(size: 18),
                               codeFont: .system(size: 16, design: .monospaced)),
              headings: .system)
    }
}
