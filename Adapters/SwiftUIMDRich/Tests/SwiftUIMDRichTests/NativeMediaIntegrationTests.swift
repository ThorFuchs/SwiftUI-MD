// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
@testable import SwiftUIMD
@testable import SwiftUIMDCore
import SwiftUIMDRich
import Testing

private func mediaFixture() throws -> NativeRasterImage {
    let context = try #require(CGContext(data: nil, width: 240, height: 120,
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 0.05, green: 0.60, blue: 0.35, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 240, height: 120))
    let data = NSMutableData()
    let encoder = try #require(CGImageDestinationCreateWithData(data as CFMutableData,
        UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(encoder, try #require(context.makeImage()), nil)
    #expect(CGImageDestinationFinalize(encoder))
    return try NativeRasterImage(data: data as Data)
}

@MainActor
private func mediaSnapshot<V: View>(_ view: V, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content: view
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .padding(12).background(Color.white)
        .environment(\.colorScheme, .light))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func mediaInk(_ image: CGImage) throws -> (green: Int, dark: Int) {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else { return (0, 0) }
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = buffer.bindMemory(to: UInt8.self)
        var green = 0, dark = 0
        for i in stride(from: 0, to: p.count, by: 4) {
            let r = Int(p[i]), g = Int(p[i+1]), b = Int(p[i+2])
            if g > 100 && g > r + 40 && g > b + 25 { green += 1 }
            if r < 100 && g < 100 && b < 100 { dark += 1 }
        }
        return (green, dark)
    }
}

@Test @MainActor func realMathAndMermaidComposeWithHostImagesAndDiagramLayout() async throws {
    _ = NSApplication.shared
    let source = #"""
    Before ![badge](host.png) and $\frac{1}{2}$ after.

    ![Cover](host.png)

    ```mermaid
    graph LR
      A[Markdown source] --> B[Portable preparation]
      B --> C[Native document rendering]
    ```

    ![Unadmitted image](https://example.org/missing.png)
    """#
    let provider = LegacyRichProvider()
    // NR09B.7c.4: the production semantic session binds the source-exact
    // host catalog and the real rich artwork into one presentation.
    let resource = try #require(MarkdownImageResourceKey("host.png"))
    let resources = try #require(NativeImageResources(source: source, images: [resource: try mediaFixture()]))
    let session = NativeSemanticDocumentSession()
    let doc = try await semanticPresentation(session, source: source, width: 520,
        resources: resources, rich: provider)
    let root = semanticRoot(doc)
    guard root.count == 4, let diagram = semanticCode(root[2]) else {
        Issue.record("Expected full mixed document"); return
    }
    let artwork = try #require(doc.richArtwork)
    #expect(artwork.blockIDs == [root[2].id])
    #expect(artwork.inlineAttachments.count == 1)
    guard let artifact = diagram.artifact,
          case .ready(let art)? = artwork.blocks.resolution(for: root[2].id, source: artifact),
          art.request.content.kind == .mermaid else {
        Issue.record("Expected actual Mermaid vector artwork"); return
    }
    let images = try #require(doc.images)
    #expect(semanticText(root[0])?.attachmentCount == 2)
    #expect(images.standaloneImage(for: root[1].id)?.label == "Cover")
    #expect(images.standaloneImage(for: root[3].id) == nil)
    #expect(semanticText(root[3])?.accessibleText == "[Image: Unadmitted image]")
    #expect(doc.display.document.source == source)

    let narrowDoc = try await semanticPresentation(session, source: source, width: 180,
        resources: resources, rich: provider)
    let wide = try mediaSnapshot(semanticView(doc), width: 520)
    let narrow = try mediaSnapshot(semanticView(narrowDoc), width: 180)
    #expect(try mediaInk(wide).green > 1000)
    #expect(try mediaInk(wide).dark > 5)
    #expect(try mediaInk(narrow).green > 1000)

    // The fit witness uses the real provider PDF. The natural-width witness
    // exercises the intrinsic branch at sufficient width, not ScrollView
    // gesture behavior. At narrow width assert viewport height only: a
    // platform ImageRenderer need not capture an interactive scrolling view.
    // The semantic code block adds its admitted local spacing once.
    let spacing = diagram.spacing.before + diagram.spacing.after
    func block(_ layout: NativeDiagramLayout) -> AnyView {
        AnyView(NativeSemanticCodeBlockView(preparation: diagram)
            .environment(\.nativeSemanticBlockArtwork, artwork.blocks)
            .nativeDiagramLayout(layout))
    }
    let fit = try mediaSnapshot(block(.fit), width: 150)
    let natural = try mediaSnapshot(block(.naturalWidth), width: CGFloat(art.width + 16))
    let viewport = try mediaSnapshot(block(.naturalWidth), width: 150)
    #expect(art.width > 150)
    #expect(try mediaInk(fit).dark > 0)
    #expect(try mediaInk(natural).dark > 0)
    #expect(abs(Double(natural.height) - (art.height + 24 + spacing)) <= 2)
    #expect(abs(Double(viewport.height) - (art.height + 24 + spacing)) <= 2)
    #expect(viewport.height > fit.height)
    #expect(provider.statistics().producerCalls == 2)
    #expect(session.statistics().planBuilds == 1)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_RICH_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr08c-mixed-wide", wide), ("nr08c-mixed-narrow", narrow),
                              ("nr08c-diagram-fit", fit), ("nr08c-diagram-natural", natural),
                              ("nr08c-diagram-viewport", viewport)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let receipt = "mathImageAttachments=2\nstandalone=\(images.standaloneBlockIDs.count)\n" +
            "producerCalls=\(provider.statistics().producerCalls)\nplanBuilds=\(session.statistics().planBuilds)\n" +
            "diagram=\(art.width)x\(art.height)\nfitHeight=\(fit.height)\nnaturalHeight=\(natural.height)\nviewportHeight=\(viewport.height)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr08c-mixed-receipt.txt"))
    }
}
#endif
