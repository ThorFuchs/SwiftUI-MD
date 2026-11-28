// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore

@main @MainActor
struct SwiftUIMDSpecimenApp: App {
    private let result: Result<Specimen, Error>

    init() {
        // Parse and prepare once, before any body evaluation.
        result = Result { try Specimen() }
    }

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Inline Specimen") {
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
    The **document** is the primary abstraction, not the *editor*. A **strong and *emphasized*** sequence and ~~obsolete text~~ belong to the same native paragraph.

    Inline code such as `let document = prepare(source)` is literal. Escaped stars: \\*literal\\*. An [inert reference][docs] does not open a URL.

    A soft
    line break wraps naturally. A hard break follows here.\\
    This begins a new line. Unicode: café, é, λ, Ελληνικά, العربية, 👩‍💻.

    An image request remains visible: ![sample diagram](/diagram.png). Raw markup stays inert: <b>not HTML</b>.

    [docs]: https://example.org/manual
    """

    let editorial: [Entry]
    let system: [Entry]

    struct Entry: Identifiable {
        let id: PreparedNodeID
        let text: NativeInlineText
    }

    init() throws {
        let document = try MarkdownPreparer().prepare(Self.source)
        let pairs = document.blocks.compactMap { block -> (PreparedNodeID, InlineTextProjection)? in
            guard case .paragraph(let runs) = block.content else { return nil }
            return (block.id, InlineTextProjection(runs, configuration: document.configuration))
        }
        editorial = pairs.map { id, projection in
            Entry(id: id, text: NativeInlineTextRenderer.prepare(projection, style: .init(
                font: .system(size: 21, design: .serif),
                codeFont: .system(size: 18, design: .monospaced),
                codeForeground: .indigo
            )))
        }
        system = pairs.map { id, projection in
            Entry(id: id, text: NativeInlineTextRenderer.prepare(projection, style: .init(
                font: .system(size: 19), codeFont: .system(size: 17, design: .monospaced)
            )))
        }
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
                    Text("Inline Specimen").font(.headline)
                    Text("NR02 · Native Text · Prepared IR").font(.caption).foregroundStyle(.secondary)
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
                VStack(alignment: .leading, spacing: 22) {
                    Text("A native reading surface")
                        .font(.system(size: 32, weight: .semibold, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                    ForEach(editorial ? specimen.editorial : specimen.system) { entry in
                        MarkdownInlineView(content: entry.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    Text("Links and images are intentionally inert. Width and style controls reuse prepared values.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
