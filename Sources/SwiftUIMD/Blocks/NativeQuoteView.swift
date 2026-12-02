// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct NativeQuoteView: View {
    let quote: NativeQuoteBlock

    var body: some View {
        NativeBlockSequenceView(placements: quote.placements)
            .padding(.vertical, 8)
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(quote.background)
            .overlay(alignment: .leading) {
                Rectangle().fill(quote.rail).frame(width: 3)
                    .accessibilityHidden(true)
            }
    }
}
