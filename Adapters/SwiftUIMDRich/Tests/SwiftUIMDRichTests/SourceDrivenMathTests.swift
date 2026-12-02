// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDRich
import Testing

@MainActor
private func mathSnapshot<V: View>(_ content: V, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content: content
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .padding(12).background(Color.white)
        .environment(\.colorScheme, .light))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func snapshotHasInk(_ image: CGImage) throws -> Bool {
    let width = image.width, height = image.height
    guard width > 0, height > 0, width <= 4096, height <= 4096 else { return false }
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = buffer.bindMemory(to: UInt8.self)
        return stride(from: 0, to: pixels.count, by: 4).contains {
            pixels[$0] < 180 && pixels[$0 + 1] < 180 && pixels[$0 + 2] < 180
        }
    }
}

@Test @MainActor func actualSourceDrivenMathAndMermaidUseTypedOccurrences() async throws {
    _ = NSApplication.shared
    let provider = LegacyRichProvider()
    let source = #"""
    # Mathematical reading

    Before $\frac{x^2+1}{y-1}$, and again $\frac{x^2+1}{y-1}$ after.

    $$\frac{x^2+1}{y-1}$$

    > Nested $\sqrt{2}$.

    ```mermaid
    graph LR
      A[Start] --> B[Done]
    ```

    Prices $12 and $34, `$code$`, and \$escaped\$ remain literal.
    """#
    let cache = MarkdownPreparationCache()
    let prepared = try await cache.prepare(.init(source, mathRecognition: .enabled))
    let doc = NativeMarkdownRenderer.prepare(prepared)
    let occurrences = doc.richOccurrences
    #expect(doc.source == source)
    #expect(occurrences.map(\.source.kind) == [.mathInline, .mathInline, .mathDisplay, .mathInline, .mermaid])
    #expect(Set(occurrences.map(\.id)).count == 5)
    guard occurrences.count == 5, doc.blocks.count >= 4 else {
        Issue.record("Expected complete mixed-document fixture"); return
    }
    #expect(occurrences[0].source == occurrences[1].source)
    var bindings: [PreparedNodeID: NativeRichResolution] = [:]
    for occurrence in occurrences {
        let request = try #require(RichArtifactRequest(content: occurrence.source))
        let art = try await provider.render(request)
        #expect(art.request == request)
        bindings[occurrence.id] = .ready(art)
    }
    #expect(provider.statistics().producerCalls == 4)
    #expect(provider.statistics().hits == 1)
    let inline = doc.prepareInlineMath(bindings: bindings)
    guard case .paragraph(let paragraph) = doc.blocks[1].content,
          case .mathDisplay = doc.blocks[2].content,
          case .quote(let quote) = doc.blocks[3].content,
          case .paragraph(let nested) = try #require(quote.placements.first).block.content else {
        Issue.record("Expected ordinary hierarchy with typed formula leaves"); return
    }
    let resolved = inline.resolvedText(for: paragraph)
    #expect(resolved.attachmentCount == 2)
    #expect(inline.resolvedText(for: nested).attachmentCount == 1)
    #expect(resolved.accessibleText == String(paragraph.attributedString.characters))
    #expect(paragraph.attachmentCount == 0)
    let view = MarkdownView(document: doc)
        .nativeRichArtifacts(bindings)
        .nativeRichInlineMath(inline)
    let wide = try mathSnapshot(view, width: 520)
    let narrow = try mathSnapshot(view, width: 180)
    let plain = try mathSnapshot(MarkdownInlineView(content: paragraph), width: 520)
    let math = try mathSnapshot(MarkdownInlineView(content: resolved), width: 520)
    #expect(narrow.height > wide.height)
    #expect(try snapshotHasInk(wide))
    #expect(try snapshotHasInk(narrow))
    #expect(try snapshotHasInk(math))
    let mathPixels = try #require(math.dataProvider?.data)
    let plainPixels = try #require(plain.dataProvider?.data)
    #expect(math.height != plain.height || math.width != plain.width ||
            !CFEqual(mathPixels, plainPixels))
    let stats = await cache.statistics()
    #expect(stats.parseAttempts == 1)
    #expect(stats.displayProjections == 1)
    #expect(provider.statistics().producerCalls == 4)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_RICH_EVIDENCE_DIR"] {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, image) in [("nr07b2-source-wide", wide), ("nr07b2-source-narrow", narrow),
                              ("nr07b2-inline-math", math), ("nr07b2-inline-fallback", plain)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: url.appendingPathComponent(name + ".png"))
        }
        let receipt = "occurrences=\(occurrences.count)\ninlineAttachments=\(resolved.attachmentCount)\n" +
            "producerCalls=\(provider.statistics().producerCalls)\ncacheHits=\(provider.statistics().hits)\n" +
            "parseAttempts=\(stats.parseAttempts)\nwide=\(wide.width)x\(wide.height)\nnarrow=\(narrow.width)x\(narrow.height)\n"
        try Data(receipt.utf8).write(to: url.appendingPathComponent("nr07b2-source-receipt.txt"))
    }
}
#endif
