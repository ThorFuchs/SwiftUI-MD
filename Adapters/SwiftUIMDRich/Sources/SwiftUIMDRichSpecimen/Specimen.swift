// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMD
import SwiftUIMDRich

@main @MainActor
struct RichSpecimen: App {
    @State private var provider = LegacyRichProvider()
    @State private var width: Double = 580
    @State private var dark = false
    @State private var edited = false

    private static let source = #"""
    # Native mathematical reading

    Text and rich vector artwork share the same native block layout.

    ```math
    \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}
    ```

    ## A diagram

    ```mermaid
    graph LR
      A[Markdown] --> B[SwiftGFM]
      B --> C[Native views]
      B --> D[Prepared artwork]
      D --> C
    ```

    ## Same formula, another occurrence

    ```math
    \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}
    ```

    Inline dollar math remains literal until the typed parser gate: $x^2$.

    ```swift
    // Ordinary code remains literal.
    ```
    """#

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Rich Artifact Specimen") {
            VStack {
                HStack {
                    Toggle("Dark", isOn: $dark)
                    Toggle("Edit source", isOn: $edited)
                    Slider(value: $width, in: 200...620)
                    Text("\(Int(width)) pt").monospacedDigit()
                }.padding()
                ScrollView {
                    NativeRichMarkdownView(
                        markdown: edited ? Self.source.replacingOccurrences(of: "e^{-x^2}", with: "e^{-2x^2}") : Self.source,
                        provider: provider)
                        .frame(width: width, alignment: .leading)
                        .padding(24)
                }
            }
            .preferredColorScheme(dark ? .dark : .light)
            .frame(minWidth: 700, minHeight: 500)
        }
    }
}
