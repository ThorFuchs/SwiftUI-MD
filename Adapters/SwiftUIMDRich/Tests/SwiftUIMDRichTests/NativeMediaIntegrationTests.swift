// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
@testable import SwiftUIMD
import SwiftUIMDCore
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
    let session = NativeRichDocumentSession()
    let request = NativeMarkdownRequest(source: .init(source, mathRecognition: .enabled))
    let key = RichDocumentIdentity(markdown: request, appearance: .light,
        mathPointSize: 18, provider: ObjectIdentifier(provider))
    await session.load(key, provider: provider)
    guard case .ready(let doc) = session.native.phase(for: request),
          doc.blocks.count == 4,
          case .paragraph(let paragraph) = doc.blocks[0].content,
          case .paragraph(let standalone) = doc.blocks[1].content,
          case .paragraph(let missing) = doc.blocks[3].content else {
        Issue.record("Expected full mixed document"); return
    }
    let math = try #require(session.inlineBindings(for: key, revision: doc.revision))
    let rich = session.bindings(for: key, revision: doc.revision)
    #expect(rich.count == 2)
    let diagramBlock = doc.blocks[2]
    guard case .ready(let art)? = rich[diagramBlock.id], art.request.content.kind == .mermaid else {
        Issue.record("Expected actual Mermaid vector artwork"); return
    }
    let resource = try #require(MarkdownImageResourceKey("host.png"))
    let resources = try #require(NativeImageResources(source: source, images: [resource: try mediaFixture()]))
    let images = doc.prepareImages(resources: resources, math: math)
    #expect(images.inlineText(for: paragraph)?.attachmentCount == 2)
    #expect(images.standaloneImage(for: standalone)?.label == "Cover")
    #expect(images.standaloneImage(for: missing) == nil)
    #expect(missing.accessibleText == "[Image: Unadmitted image]")
    #expect(doc.source == source)

    let document = MarkdownView(document: doc)
        .nativeRichArtifacts(rich)
        .nativeRichInlineMath(math)
        .nativePreparedImages(images)
    let wide = try mediaSnapshot(document, width: 520)
    let narrow = try mediaSnapshot(document, width: 180)
    #expect(try mediaInk(wide).green > 1000)
    #expect(try mediaInk(wide).dark > 5)
    #expect(try mediaInk(narrow).green > 1000)

    // The fit witness uses the real provider PDF. The natural-width witness
    // exercises the intrinsic branch at sufficient width, not ScrollView
    // gesture behavior. At narrow width assert viewport height only: a
    // platform ImageRenderer need not capture an interactive scrolling view.
    let fit = try mediaSnapshot(MarkdownBlockView(block: diagramBlock)
        .nativeRichArtifacts(rich).nativeDiagramLayout(.fit), width: 150)
    let natural = try mediaSnapshot(MarkdownBlockView(block: diagramBlock)
        .nativeRichArtifacts(rich).nativeDiagramLayout(.naturalWidth),
        width: CGFloat(art.width + 16))
    let viewport = try mediaSnapshot(MarkdownBlockView(block: diagramBlock)
        .nativeRichArtifacts(rich).nativeDiagramLayout(.naturalWidth), width: 150)
    #expect(art.width > 150)
    #expect(try mediaInk(fit).dark > 0)
    #expect(try mediaInk(natural).dark > 0)
    #expect(abs(Double(natural.height) - (art.height + 24)) <= 2)
    #expect(abs(Double(viewport.height) - (art.height + 24)) <= 2)
    #expect(viewport.height > fit.height)
    #expect(provider.statistics().producerCalls == 2)
    #expect(session.native.statistics().nativeBuilds == 1)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_RICH_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr08c-mixed-wide", wide), ("nr08c-mixed-narrow", narrow),
                              ("nr08c-diagram-fit", fit), ("nr08c-diagram-natural", natural),
                              ("nr08c-diagram-viewport", viewport)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let receipt = "mathImageAttachments=2\nstandalone=\(images.standaloneCount)\n" +
            "producerCalls=\(provider.statistics().producerCalls)\nnativeBuilds=\(session.native.statistics().nativeBuilds)\n" +
            "diagram=\(art.width)x\(art.height)\nfitHeight=\(fit.height)\nnaturalHeight=\(natural.height)\nviewportHeight=\(viewport.height)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr08c-mixed-receipt.txt"))
    }
}
#endif
