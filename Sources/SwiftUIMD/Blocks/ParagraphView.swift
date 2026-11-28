// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct ParagraphView: View {
    let text: NativeInlineText

    var body: some View {
        MarkdownInlineView(content: text)
            .fixedSize(horizontal: false, vertical: true)
    }
}
