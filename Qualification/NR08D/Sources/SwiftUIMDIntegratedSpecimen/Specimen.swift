// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDHighlight
import SwiftUIMDRich
import SwiftUIMDIntegratedQualification

@main @MainActor
struct IntegratedSpecimen: App {
    @State private var rich = LegacyRichProvider()
    @State private var analyzer = CodeHighlightPreparation()
    @State private var artwork: NativeRasterImage?
    @State private var catalog: NativeImageResources?
    @State private var issue: String?
    @State private var dark = false
    @State private var system = false
    @State private var lazyBlocks = false
    @State private var images = true
    @State private var highlighting = true
    @State private var natural = false
    @State private var edited = false
    @State private var width: Double = 640

    private var source: String {
        edited ? IntegratedReadingFixture.editedMarkdown : IntegratedReadingFixture.markdown
    }

    private func prepareCatalog(source: String) {
        do {
            let image: NativeRasterImage
            if let artwork { image = artwork } else { image = try IntegratedReadingFixture.artwork() }
            artwork = image
            catalog = try IntegratedReadingFixture.resources(source: source, artwork: image)
            issue = nil
        } catch {
            catalog = nil
            issue = String(describing: error)
        }
    }

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Integrated Rich Documents") {
            VStack(spacing: 8) {
                HStack {
                    Toggle("Dark", isOn: $dark)
                    Toggle("System style", isOn: $system)
                    Toggle("Lazy blocks", isOn: $lazyBlocks)
                    Toggle("Edit source", isOn: $edited)
                }
                HStack {
                    Toggle("Images", isOn: $images)
                    Toggle("Highlight", isOn: $highlighting)
                    Toggle("Natural diagrams", isOn: $natural)
                    Slider(value: $width, in: 200...760)
                    Text("\(Int(width)) pt").monospacedDigit()
                }
                if let issue { Text(verbatim: issue).font(.caption) }
                Divider()
                ScrollView {
                    IntegratedReader(source: source, rich: rich, analyzer: analyzer,
                        resources: images ? catalog : nil,
                        style: system ? .system : .editorial,
                        layout: lazyBlocks ? .lazy : .eager,
                        diagrams: natural ? .naturalWidth : .fit,
                        highlighting: highlighting)
                        .frame(width: width, alignment: .leading)
                        .padding(24)
                }
            }
            .padding()
            .task(id: source) { prepareCatalog(source: source) }
            .preferredColorScheme(dark ? .dark : .light)
            .frame(minWidth: 860, minHeight: 540)
        }
    }
}
