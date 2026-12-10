// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftGFM
import SwiftUIMDCore

/// NR09B.7c.3: the one source-driven semantic presentation behind both
/// public views. A style-less view uses the embedded, donor-verified
/// canonical default; no hand-written defaults or second resolver.
enum NativeSemanticSourceRequest {
    /// NR10.5 R2b: a host-prepared document; never parsed again.
    static func make(document: PreparedMarkdownDocument, block: PreparedNodeID? = nil,
        style: SemanticStyleSnapshot?,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments) -> Result<SemanticMarkdownRequest, any Error> {
        Result {
            SemanticMarkdownRequest(document: document, block: block,
                style: try style ?? SemanticStyleSnapshot.canonicalDefault(), adjustments: adjustments)
        }
    }

    static func make(markdown: String, configuration: MarkdownConfiguration,
        mathRecognition: MarkdownMathRecognition, style: SemanticStyleSnapshot?,
        adjustments: SemanticStyleContract.ReaderThemeAdjustments) -> Result<SemanticMarkdownRequest, any Error> {
        Result {
            SemanticMarkdownRequest(source: .init(markdown, configuration: configuration,
                mathRecognition: mathRecognition),
                style: try style ?? SemanticStyleSnapshot.canonicalDefault(), adjustments: adjustments)
        }
    }

    /// Every presentation input, derived from the request and the actual
    /// environment. Width is the measured whole-point container width.
    @MainActor
    static func inputs(_ request: SemanticMarkdownRequest, colorScheme: ColorScheme, width: Double,
        resources: NativeImageResources?, highlighting: NativeCodeHighlightOptions?,
        richProvider: (any NativeRichArtifactProvider)?, mathPointSize: Double,
        links: (any NativeLinkAuthority)? = nil,
        navigator: (any NativeDocumentNavigator)? = nil,
        language: SemanticAccessibilityStrings.Language = .english,
        admission: SpecialContentAdmission = .standard,
        engineCatalog: MarkdownEngineCatalog = .none)
        -> NativeSemanticPresentationInputs {
        let dark = colorScheme == .dark
        return .init(request: request, mode: dark ? .dark : .light, width: width,
            imageCatalog: resources?.identity,
            highlightProvider: highlighting.map { ObjectIdentifier($0.provider) },
            codeTheme: highlighting.map { dark ? $0.dark : $0.light },
            richProvider: richProvider.map { ObjectIdentifier($0) },
            mathPointSize: mathPointSize, linkAuthority: links.map { ObjectIdentifier($0) },
            navigator: navigator.map { ObjectIdentifier($0) }, language: language, admission: admission,
            engineCatalog: engineCatalog)
    }
}

/// One published presentation, with all of its revision-bound bindings.
@MainActor
struct NativeSemanticPresentationView: View {
    let presentation: NativeSemanticPresentation
    let layout: MarkdownLayoutMode

    var body: some View {
        NativeSemanticSequenceView(preparation: presentation.preparation,
            codeHighlights: presentation.codeHighlights, richArtwork: presentation.richArtwork,
            images: presentation.images, layout: layout, links: presentation.links,
            notes: presentation.notes)
    }
}

@MainActor
struct NativeSemanticSourceContent: View {
    let request: Result<SemanticMarkdownRequest, any Error>
    let layout: MarkdownLayoutMode
    let highlighting: NativeCodeHighlightOptions?
    let richProvider: (any NativeRichArtifactProvider)?
    let mathPointSize: Double
    let source: String
    var links: (any NativeLinkAuthority)? = nil
    var navigator: (any NativeDocumentNavigator)? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.locale) private var locale
    private var strings: SemanticAccessibilityStrings { .init(localeIdentifier: locale.identifier) }
    @Environment(\.nativeImageResources) private var resources
    @Environment(\.markdownSpecialContentAdmission) private var admission
    @Environment(\.markdownEngineCatalog) private var engineCatalog
    // NR10.5 R2b/R3: plans and engines are shared by every view.
    @State private var session = NativeSemanticDocumentSession(plans: .shared, engines: .shared)
    @State private var width: Double = 0

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: Double.self) { proxy in
                Double(proxy.size.width.rounded(.down))
            } action: { width = $0 }
    }

    @ViewBuilder private var content: some View {
        switch request {
        case .failure(let error):
            NativeSemanticSourceFailure(reason: String(describing: error), source: source, strings: strings)
        case .success(let request):
            let inputs = NativeSemanticSourceRequest.inputs(request, colorScheme: colorScheme,
                width: width, resources: resources, highlighting: highlighting,
                richProvider: richProvider, mathPointSize: mathPointSize, links: links,
                navigator: navigator,
                language: strings.language, admission: admission, engineCatalog: engineCatalog)
            Group {
                switch session.phase(for: inputs) {
                case .idle, .loading:
                    if request.prepared != nil {
                        // NR10.5 R2c: a prepared document never shows a
                        // preparation phase; it is presented as soon as
                        // the container width is known.
                        Color.clear.frame(height: 0)
                    } else {
                        ProgressView { Text(verbatim: strings.preparingDocument) }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                case .ready(let presentation):
                    NativeSemanticPresentationView(presentation: presentation, layout: layout)
                case .failed(let reason):
                    NativeSemanticSourceFailure(reason: reason, source: source, strings: strings)
                }
            }
            .onChange(of: inputs, initial: true) {
                // NR10.5 R2c: synchronous for prepared documents, in the
                // update that changed the inputs; never in the view body.
                session.present(inputs, resources: resources, highlighting: highlighting,
                    richProvider: richProvider, links: links, navigator: navigator)
            }
            .onDisappear { session.releaseEngines() }
            .task(id: inputs) {
                // No preparation before the container has a real width.
                guard inputs.width > 0 else { return }
                await session.load(inputs, resources: resources, highlighting: highlighting,
                    richProvider: richProvider, links: links, navigator: navigator)
            }
        }
    }
}

/// A refused style, profile or preparation never makes the source vanish.
@MainActor
private struct NativeSemanticSourceFailure: View {
    let reason: String
    let source: String
    let strings: SemanticAccessibilityStrings

    var body: some View {
        let preview = String(source.prefix(4096))
        VStack(alignment: .leading, spacing: 8) {
            Label { Text(verbatim: strings.preparationFailed) } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
                .font(.headline)
            Text(verbatim: reason).font(.caption)
            Text(verbatim: preview).font(.system(.body, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
            if source.count > preview.count {
                Text(verbatim: strings.sourcePreviewTruncated).font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
