// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore

@main @MainActor
struct SwiftUIMDSpecimenApp: App {
    private let result: Result<Specimen, Error>

    init() {
        // A single whole-document parse; both styles are prepared once.
        result = Result { try Specimen() }
    }

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Document Specimen") {
            switch result {
            case .success(let specimen):
                SpecimenView(specimen: specimen)
            case .failure(let error):
                ContentUnavailableView("Preparation failed", systemImage: "exclamationmark.triangle",
                                       description: Text(verbatim: String(describing: error)))
            }
        }
        .defaultSize(width: 820, height: 740)
    }
}

@MainActor
private struct Specimen {
    static let source = """
    # A native reading surface

    The **document** is the primary abstraction, not the *editor*. A **strong and *emphasized*** sequence and ~~obsolete text~~ belong to one native paragraph.

    ## Prepare once, render anywhere

    Inline code such as `let document = prepare(source)` is literal. Escaped stars: \\*literal\\*. An [inert reference][docs] does not open a URL.

    A soft
    line break wraps naturally. A hard break follows here.\\
    This begins a new line. Unicode: café, é, λ, Ελληνικά, العربية, 👩‍💻.

    ```swift
    let document = try MarkdownPreparer().prepare(source)
    let presentation = NativeMarkdownRenderer.prepare(document)
    ```

    ---

    ### Semantic block views

    The document has explicit sibling spacing. Both appearances are prepared; resizing only reflows the native views.

    #### Heading level four

    ##### Heading level five

    ###### Heading level six

    An image request remains visible: ![sample diagram](/diagram.png). Raw inline markup stays inert: <b>not HTML</b>.

    > **A native quotation** preserves the complete child sequence.
    >
    > > Nested quotation with *emphasis* and `inline code`.

    ## Lists and tasks

    8. First item
       - A nested bullet
       - [x] Native text
       - [ ] Attachment rendering
    9. Another item with a long description that wraps in the reading column.
    10. Final item

    ## Native table

    | Component | Status | Count |
    | :--- | :---: | ---: |
    | Parser | **Ready** | 27 |
    | Native text | *Ready* | 21 |
    | Grid | `Native` | 3 |
    | Empty cell | | 0 |

    A wide table can be scrolled horizontally when necessary.

    [docs]: https://example.org/manual
    """

    let editorial: NativeMarkdownDocument
    let system: NativeMarkdownDocument

    init() throws {
        let document = try MarkdownPreparer().prepare(Self.source)
        editorial = NativeMarkdownRenderer.prepare(document, style: .editorial)
        system = NativeMarkdownRenderer.prepare(document, style: .system)
    }
}

private struct SpecimenView: View {
    let specimen: Specimen
    @State private var width: Double = 560
    @State private var editorial = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Document Specimen").font(.headline)
                    Text("NR04 · Native compound blocks · Prepared IR").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("Style", selection: $editorial) {
                    Text("Editorial").tag(true)
                    Text("System").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 190)
                Slider(value: $width, in: 180...600)
                    .frame(width: 130)
                Text("\(Int(width)) pt").font(.caption.monospacedDigit())
                    .frame(width: 48, alignment: .trailing)
            }
            .padding(16)
            Divider()
            ScrollView {
                MarkdownView(document: editorial ? specimen.editorial : specimen.system)
                    .frame(width: width, alignment: .leading)
                    .padding(30)
                    .background(.background, in: RoundedRectangle(cornerRadius: 12))
                    .padding(20)
            }
            .background(.quaternary.opacity(0.35))
        }
        .frame(minWidth: 700, minHeight: 460)
    }
}
#endif
