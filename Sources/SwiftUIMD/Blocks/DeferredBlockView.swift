// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct DeferredBlockView: View {
    let value: NativeDeferredBlock

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: value.preview.kind.label + " · Text preview only")
                .font(.caption.weight(.semibold))
            if !value.preview.text.isEmpty {
                Text(verbatim: value.preview.text)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Original Markdown retained")
                .font(.caption2)
        }
        .foregroundStyle(value.foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(value.background, in: RoundedRectangle(cornerRadius: 8))
    }
}
