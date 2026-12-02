// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

/// The first column is shared by all sibling markers. The second contains
/// each item's complete prepared block sequence, including nesting.
struct NativeListView: View {
    let list: NativeListBlock

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 9, verticalSpacing: 0) {
            ForEach(list.items) { item in
                GridRow(alignment: .top) {
                    marker(item)
                        .padding(.top, CGFloat(item.gapBefore))
                        .gridColumnAlignment(.trailing)
                    NativeBlockSequenceView(placements: item.placements)
                        .padding(.top, CGFloat(item.gapBefore))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func marker(_ item: NativeListItem) -> some View {
        HStack(spacing: 5) {
            if case .ordered = item.marker {
                Text(verbatim: item.marker.text)
                    .foregroundStyle(list.markerForeground)
            } else if item.checked == nil {
                Text(verbatim: item.marker.text)
                    .foregroundStyle(list.markerForeground)
                    .accessibilityHidden(true)
            }
            if let checked = item.checked {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .foregroundStyle(list.taskForeground)
                    .accessibilityLabel(checked ? Text("Checked task") : Text("Unchecked task"))
            }
        }
        .font(list.markerFont.monospacedDigit())
        .fixedSize(horizontal: true, vertical: false)
    }
}
