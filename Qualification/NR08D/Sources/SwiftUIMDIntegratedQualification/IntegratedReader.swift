// SPDX-License-Identifier: Apache-2.0
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDHighlight
import SwiftUIMDRich
import UniformTypeIdentifiers

/// Authored fixture only: no downloaded assets or implicit URL resolution.
public enum IntegratedReadingFixture {
    public static let markdown = #"""
    # Integrated reading

    A ![badge](sample.png) and $\frac{1}{2}$, again $\frac{1}{2}$.

    ![Cover](sample.png)

    $$\frac{1}{2}$$

    > A quote with $\sqrt{2}$.
    >
    > FENCEpython
    > def answer():
    >     return 42
    > FENCE

    FENCEswift
    let answer = 42
    let text = "café é 👩‍💻"
    FENCE

    - [x] Done
    - [ ] Pending

    | Name | Value |
    | --- | ---: |
    | Answer | 42 |

    FENCEmermaid
    graph LR
      A[Markdown source] --> B[Portable preparation]
      B --> C[Native rendering]
    FENCE

    Unknown $\thisCommandDoesNotExistNR08D$ and valid $x^2$.

    FENCEnr08d-unknown
    This source remains literal.
    FENCE

    ![Missing resource](https://example.org/not-admitted.png)

    [Manual](/manual), **strong text**, and code `$code$`.
    """#

    public static var editedMarkdown: String {
        markdown.replacingOccurrences(of: "let answer = 42", with: "let answer = 43")
            .replacingOccurrences(of: "$x^2$", with: "$x^3$")
    }

    public static func artwork() throws -> NativeRasterImage {
        guard let context = CGContext(data: nil, width: 240, height: 120,
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw NativeImageAdmissionError.invalidImage
        }
        // High-contrast green witness with an inspectable, asymmetric band.
        context.setFillColor(CGColor(red: 0.05, green: 0.60, blue: 0.35, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 240, height: 120))
        context.setFillColor(CGColor(red: 0.96, green: 0.90, blue: 0.72, alpha: 1))
        context.fill(CGRect(x: 20, y: 20, width: 32, height: 80))
        let data = NSMutableData()
        guard let image = context.makeImage(),
              let encoder = CGImageDestinationCreateWithData(data as CFMutableData,
                  UTType.png.identifier as CFString, 1, nil) else {
            throw NativeImageAdmissionError.invalidImage
        }
        CGImageDestinationAddImage(encoder, image, nil)
        guard CGImageDestinationFinalize(encoder) else {
            throw NativeImageAdmissionError.invalidImage
        }
        return try NativeRasterImage(data: data as Data)
    }

    @MainActor
    public static func resources(source: String, artwork: NativeRasterImage) throws -> NativeImageResources {
        guard let key = MarkdownImageResourceKey("sample.png"),
              let catalog = NativeImageResources(source: source, images: [key: artwork]) else {
            throw NativeImageAdmissionError.decodedBudget
        }
        return catalog
    }
}

/// Public-API-only consumer of the production source-driven renderer. This
/// target is also built for generic iOS Simulator to check the combined graph.
@MainActor
public struct IntegratedReader: View {
    private let source: String
    private let rich: LegacyRichProvider
    private let analyzer: CodeHighlightPreparation
    private let resources: NativeImageResources?
    private let style: NativeMarkdownStyle
    private let layout: MarkdownLayoutMode
    private let diagrams: NativeDiagramLayout
    private let highlighting: Bool

    public init(source: String, rich: LegacyRichProvider, analyzer: CodeHighlightPreparation,
                resources: NativeImageResources?, style: NativeMarkdownStyle = .editorial,
                layout: MarkdownLayoutMode = .eager, diagrams: NativeDiagramLayout = .fit,
                highlighting: Bool = true) {
        self.source = source
        self.rich = rich
        self.analyzer = analyzer
        self.resources = resources
        self.style = style
        self.layout = layout
        self.diagrams = diagrams
        self.highlighting = highlighting
    }

    public var body: some View {
        NativeRichMarkdownView(markdown: source, provider: rich, style: style, layout: layout,
            codeHighlighting: highlighting ? .init(provider: analyzer) : nil)
            .nativeImageResources(resources)
            .nativeDiagramLayout(diagrams)
    }
}
