// SPDX-License-Identifier: Apache-2.0
import SwiftUI

/// A prepared native highlight, or the original literal. No analysis in body.
struct CodeBlockView: View {
    let code: NativeCodeBlock
    @Environment(\.nativeCodeHighlightPresentation) private var highlights

    var body: some View {
        let prepared = highlights?.highlightedCode(for: code)
        VStack(alignment: .leading, spacing: 8) {
            if !code.info.isEmpty {
                Text(verbatim: code.info)
                    .font(.caption.monospaced())
                    .foregroundStyle(prepared?.foreground ?? code.foreground)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Group {
                if let prepared {
                    Text(prepared.attributedString)
                } else {
                    Text(verbatim: code.literal)
                        .font(code.font)
                        .foregroundStyle(code.foreground)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(prepared?.background ?? code.background, in: RoundedRectangle(cornerRadius: 8))
    }
}
