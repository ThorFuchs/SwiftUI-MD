// SPDX-License-Identifier: Apache-2.0
import SwiftUI

/// The host owns scroll, paper, padding, selection and preparation lifecycle.
public struct MarkdownView: View {
    public let document: NativeMarkdownDocument

    public init(document: NativeMarkdownDocument) { self.document = document }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(document.placements) { placement in
                MarkdownBlockView(block: placement.block)
                    .padding(.top, CGFloat(placement.gapBefore))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.disabled)
    }
}

/// External sibling spacing belongs to the composing container.
public struct MarkdownBlockView: View {
    public let block: NativeMarkdownBlock

    public init(block: NativeMarkdownBlock) { self.block = block }

    public var body: some View {
        Group {
            switch block.content {
            case .paragraph(let text):
                ParagraphView(text: text)
            case .heading(let level, let text):
                HeadingView(level: level, text: text)
            case .code(let code):
                CodeBlockView(code: code)
            case .thematicBreak(let ink):
                ThematicBreakView(ink: ink)
            case .deferred(let value):
                DeferredBlockView(value: value)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.disabled)
    }
}
