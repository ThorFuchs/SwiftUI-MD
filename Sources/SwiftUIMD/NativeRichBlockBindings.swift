// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import SwiftUIMDCore

public struct NativeRichOccurrence: Sendable {
    public let id: PreparedNodeID
    public let source: RichArtifactSource
}

extension NativeMarkdownDocument {
    /// Traverse already prepared block hierarchy; no second grammar.
    public var richOccurrences: [NativeRichOccurrence] {
        var pending = Array(blocks.reversed())
        var result: [NativeRichOccurrence] = []
        while let block = pending.popLast() {
            switch block.content {
            case .paragraph(let text), .heading(_, let text):
                result.append(contentsOf: text.mathPlan?.occurrences ?? [])
            case .mathDisplay(let math):
                result.append(.init(id: block.id, source: math.source))
            case .code(let code):
                if let source = code.richSource { result.append(.init(id: block.id, source: source)) }
            case .quote(let quote):
                pending.append(contentsOf: quote.placements.reversed().map(\.block))
            case .list(let list):
                for item in list.items.reversed() {
                    pending.append(contentsOf: item.placements.reversed().map(\.block))
                }
            case .table(let table):
                for row in table.rows {
                    for cell in row.cells {
                        result.append(contentsOf: cell.text.mathPlan?.occurrences ?? [])
                    }
                }
            default: break
            }
        }
        return result
    }
}

/// Bind only completed artifacts to exact source occurrences. Producer failure
/// stays visible as the original code plus a short diagnostic.
public enum NativeRichResolution: Sendable {
    case ready(NativeRichPDF)
    case failed(RichArtifactSource, String)

    public var source: RichArtifactSource {
        switch self {
        case .ready(let art): art.request.content
        case .failed(let source, _): source
        }
    }
}

private struct NativeRichBindingsKey: EnvironmentKey {
    static let defaultValue: [PreparedNodeID: NativeRichResolution] = [:]
}

extension EnvironmentValues {
    var nativeRichBindings: [PreparedNodeID: NativeRichResolution] {
        get { self[NativeRichBindingsKey.self] }
        set { self[NativeRichBindingsKey.self] = newValue }
    }
}

extension View {
    /// Host controls the request lifecycle and supplies current-revision bindings.
    /// The root renderer never starts a provider or loads an asset.
    public func nativeRichArtifacts(_ bindings: [PreparedNodeID: NativeRichResolution]) -> some View {
        environment(\.nativeRichBindings, bindings)
    }
}

struct NativeRichCodeView: View {
    let id: PreparedNodeID
    let code: NativeCodeBlock
    @Environment(\.nativeRichBindings) private var bindings
    @Environment(\.nativeDiagramLayout) private var diagramLayout

    var body: some View {
        if let source = code.richSource, let resolution = bindings[id], resolution.source == source {
            switch resolution {
            case .ready(let art):
                if source.kind == .mermaid {
                    NativeDiagramView(artwork: art, layout: diagramLayout)
                        .frame(maxWidth: .infinity)
                } else {
                    NativeRichPDFView(artwork: art)
                        .frame(maxWidth: .infinity)
                }
            case .failed(_, let diagnostic):
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: String(diagnostic.prefix(500)))
                        .font(.caption).foregroundStyle(.secondary)
                    CodeBlockView(code: code)
                }
            }
        } else {
            CodeBlockView(code: code)
        }
    }
}

/// Display formulas retain their own semantic identity, never disguised as
/// image or code nodes. Unbound, pending and failed values stay readable.
struct NativeRichMathBlockView: View {
    let id: PreparedNodeID
    let math: NativeMathBlock
    @Environment(\.nativeRichBindings) private var bindings

    var body: some View {
        if let resolution = bindings[id], resolution.source == math.source {
            switch resolution {
            case .ready(let art):
                NativeRichPDFView(artwork: art)
                    .frame(maxWidth: .infinity)
            case .failed(_, let diagnostic):
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: String(diagnostic.prefix(500)))
                        .font(.caption).foregroundStyle(.secondary)
                    fallback
                }
            }
        } else {
            fallback
        }
    }

    private var fallback: some View {
        MarkdownInlineView(content: math.fallback)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
