// SPDX-License-Identifier: Apache-2.0
import SwiftUI

/// Literal wrapping code: no highlighter, execution or Markdown parsing.
struct CodeBlockView: View {
    let code: NativeCodeBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !code.info.isEmpty {
                Text(verbatim: code.info)
                    .font(.caption.monospaced())
                    .foregroundStyle(code.foreground)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(verbatim: code.literal)
                .font(code.font)
                .foregroundStyle(code.foreground)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(code.background, in: RoundedRectangle(cornerRadius: 8))
    }
}
