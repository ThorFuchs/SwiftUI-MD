// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct ParagraphView: View {
    let text: NativeInlineText
    @Environment(\.nativePreparedImages) private var images

    var body: some View {
        if let image = images?.standaloneImage(for: text) {
            NativeRasterImageView(image: image.image, label: image.label)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            MarkdownInlineView(content: text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
