// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import SwiftUIMDCore
import SwiftUIMD
import SwiftUIMDRich

@main @MainActor
struct RichSpecimen: App {
    @State private var provider = LegacyRichProvider()
    @State private var width: Double = 580
    @State private var dark = false
    @State private var edited = false
    @State private var showImages = true
    @State private var naturalDiagrams = false
    @State private var sampleImage: NativeRasterImage?
    @State private var resources: NativeImageResources?
    @State private var imageError: String?

    private static let source = #"""
    # Native mathematical reading

    Text and rich vector artwork share the same native block layout.

    ```math
    \int_0^\infty e^{-x^2}\,dx = \frac{\sqrt{\pi}}{2}
    ```

    ## Host-admitted images

    ![Sample color bands](demo.png)

    A small inline image ![Color bands](demo.png) shares a line with $x^2$.

    ![Unadmitted resource](https://example.org/no-fetch.png)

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

    Inline mathematics now uses the typed parser: $E=mc^2$, then $\\frac{x^2+1}{y-1}$ and again $\\frac{x^2+1}{y-1}$.

    > A nested quotation with $\\sqrt{2}$.

    $$
    \\sum_{k=1}^{n} k = \\frac{n(n+1)}{2}
    $$

    Prices such as $12 and $34, escaped dollars \\$literal\\$, and `$code$` remain ordinary text.

    ```swift
    // Ordinary code remains literal.
    ```
    """#

    private var displayedSource: String {
        edited ? Self.source.replacingOccurrences(of: "e^{-x^2}", with: "e^{-2x^2}")
            .replacingOccurrences(of: "E=mc^2", with: "a^2+b^2=c^2") : Self.source
    }

    private static func makeImage() throws -> NativeRasterImage {
        guard let context = CGContext(data: nil, width: 360, height: 180,
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw NativeImageAdmissionError.invalidImage
        }
        let colors = [
            CGColor(red: 0.08, green: 0.30, blue: 0.35, alpha: 1),
            CGColor(red: 0.44, green: 0.66, blue: 0.55, alpha: 1),
            CGColor(red: 0.93, green: 0.84, blue: 0.67, alpha: 1),
        ]
        for (index, color) in colors.enumerated() {
            context.setFillColor(color)
            context.fill(CGRect(x: index * 120, y: 0, width: 120, height: 180))
        }
        let data = NSMutableData()
        guard let image = context.makeImage(),
              let encoder = CGImageDestinationCreateWithData(data as CFMutableData,
                    UTType.png.identifier as CFString, 1, nil) else {
            throw NativeImageAdmissionError.invalidImage
        }
        CGImageDestinationAddImage(encoder, image, nil)
        guard CGImageDestinationFinalize(encoder) else { throw NativeImageAdmissionError.invalidImage }
        return try NativeRasterImage(data: data as Data)
    }

    private func prepareResources(for source: String) {
        do {
            let image: NativeRasterImage
            if let sampleImage { image = sampleImage } else { image = try Self.makeImage() }
            guard let key = MarkdownImageResourceKey("demo.png"),
                  let catalog = NativeImageResources(source: source, images: [key: image]) else {
                throw NativeImageAdmissionError.decodedBudget
            }
            sampleImage = image
            resources = catalog
            imageError = nil
        } catch {
            resources = nil
            imageError = String(describing: error)
        }
    }

    var body: some Scene {
        WindowGroup("SwiftUI-MD · Rich Artifact Specimen") {
            VStack {
                HStack {
                    Toggle("Dark", isOn: $dark)
                    Toggle("Edit source", isOn: $edited)
                    Toggle("Images", isOn: $showImages)
                    Toggle("Natural diagrams", isOn: $naturalDiagrams)
                    Slider(value: $width, in: 200...620)
                    Text("\(Int(width)) pt").monospacedDigit()
                }.padding()
                if let imageError { Text(verbatim: imageError).font(.caption) }
                ScrollView {
                    NativeRichMarkdownView(
                        markdown: displayedSource,
                        provider: provider)
                        .nativeImageResources(showImages ? resources : nil)
                        .nativeDiagramLayout(naturalDiagrams ? .naturalWidth : .fit)
                        .frame(width: width, alignment: .leading)
                        .padding(24)
                }
            }
            .task(id: displayedSource) { prepareResources(for: displayedSource) }
            .preferredColorScheme(dark ? .dark : .light)
            .frame(minWidth: 1000, minHeight: 500)
        }
    }
}
