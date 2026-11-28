// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMD
import SwiftUIMDHighlight

@main @MainActor
struct HighlightSpecimen: App {
    @State private var analyzer = CodeHighlightPreparation()
    @State private var dark = false
    @State private var systemStyle = false
    @State private var enabled = true
    @State private var width: Double = 560

    private static let source = #"""
    # Reading code

    An ordinary document with native code and explicit syntax colors.

    ```swift
    struct Reader: View {
        let source: String
        var body: some View {
            MarkdownView(markdown: source)
        }
    }
    ```

    ## A different language

    ```python
    def greet(name: str) -> str:
        return f"Hello, {name}!"
    ```

    > ```json
    > {"name": "café é 👩‍💻", "count": 42}
    > ```

    ```unknown-language
    The original code remains visible.
    ```
    """#

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Code Specimen") {
            VStack {
                HStack {
                    Toggle("Highlight", isOn: $enabled)
                    Toggle("Dark", isOn: $dark)
                    Toggle("System", isOn: $systemStyle)
                    Slider(value: $width, in: 200...620)
                    Text("\(Int(width)) pt").monospacedDigit()
                }.padding()
                ScrollView {
                    MarkdownView(markdown: Self.source,
                                 style: systemStyle ? .system : .editorial,
                                 codeHighlighting: enabled ? .init(provider: analyzer) : nil)
                        .frame(width: width, alignment: .leading)
                        .padding(24)
                }
            }
            .preferredColorScheme(dark ? .dark : .light)
            .frame(minWidth: 720, minHeight: 500)
        }
    }
}
