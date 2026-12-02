// SPDX-License-Identifier: Apache-2.0
import SwiftUI

struct ThematicBreakView: View {
    let ink: Color

    var body: some View {
        Rectangle()
            .fill(ink)
            .frame(height: 1)
            .accessibilityLabel("Thematic break")
    }
}
