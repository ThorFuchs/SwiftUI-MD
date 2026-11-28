// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDHighlight
import Testing

@MainActor
private func capture<V: View>(_ view: V, width: CGFloat, dark: Bool) throws -> CGImage {
    let renderer = ImageRenderer(content: view
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .padding(12)
        .background(dark ? Color.black : Color.white)
        .environment(\.colorScheme, dark ? .dark : .light))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func keywordInk(_ image: CGImage) throws -> Int {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else { return 0 }
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let pixels = buffer.bindMemory(to: UInt8.self)
        return stride(from: 0, to: pixels.count, by: 4).reduce(into: 0) { count, i in
            let r = Int(pixels[i]), g = Int(pixels[i + 1]), b = Int(pixels[i + 2])
            if r > 90 && r > g + 30 && r > b + 20 { count += 1 }
        }
    }
}

@Test @MainActor func actualSwiftHighlightTokensDrawInNativeCodeBlocksAcrossThemesAndWidths() async throws {
    let source = #"""
    ```swift
    struct Reader {
        let title = "café é 👩‍💻"
        let description = "A long line of code whose content must survive native wrapping"
        // A comment
        let count = 42
    }
    ```

    > ```python
    > def answer():
    >     return 42
    > ```

    ```unknown-nr08
    This is ordinary literal code.
    ```

    ```math
    x^2
    ```
    """#
    let cache = MarkdownPreparationCache()
    let display = try await cache.prepare(.init(source))
    let doc = NativeMarkdownRenderer.prepare(display)
    let analyzer = CodeHighlightPreparation()
    let analysis = try await analyzer.prepare(display)
    #expect(analysis.attempts == 2)
    #expect(analysis.results.count == 3)
    #expect(doc.source == source)
    let light = doc.prepareCodeHighlights(analysis, theme: .light)
    let dark = doc.prepareCodeHighlights(analysis, theme: .dark)
    #expect(light.count == 2)
    #expect(dark.count == 2)
    let first = try #require(doc.blocks.first)
    guard case .code(let code) = first.content else {
        Issue.record("Expected code block"); return
    }
    let lightCode = try #require(light.highlightedCode(for: code))
    let darkCode = try #require(dark.highlightedCode(for: code))
    #expect(String(lightCode.attributedString.characters).utf8.elementsEqual(code.literal.utf8))
    #expect(String(darkCode.attributedString.characters).utf8.elementsEqual(code.literal.utf8))
    let plain = try capture(MarkdownBlockView(block: first), width: 520, dark: false)
    let lightBlock = try capture(MarkdownBlockView(block: first).nativeCodeHighlights(light),
                                 width: 520, dark: false)
    let darkBlock = try capture(MarkdownBlockView(block: first).nativeCodeHighlights(dark),
                                width: 520, dark: true)
    let narrow = try capture(MarkdownBlockView(block: first).nativeCodeHighlights(light),
                             width: 190, dark: false)
    let lightInk = try keywordInk(lightBlock)
    let darkInk = try keywordInk(darkBlock)
    #expect(lightInk > 5)
    #expect(darkInk > 5)
    #expect(try keywordInk(plain) == 0)
    #expect(narrow.height > lightBlock.height)
    let mixed = try capture(MarkdownView(document: doc).nativeCodeHighlights(light), width: 520, dark: false)
    #expect(try keywordInk(mixed) > lightInk)
    let stats = await cache.statistics()
    #expect(stats.parseAttempts == 1)
    #expect(stats.displayProjections == 1)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_HIGHLIGHT_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr08b-code-plain", plain), ("nr08b-code-light", lightBlock),
                              ("nr08b-code-dark", darkBlock), ("nr08b-code-narrow", narrow),
                              ("nr08b-document", mixed)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let receipt = "attempts=\(analysis.attempts)\npreparedBlocks=\(light.count)\nparses=\(stats.parseAttempts)\n" +
            "lightKeywordPixels=\(lightInk)\ndarkKeywordPixels=\(darkInk)\n" +
            "wide=\(lightBlock.width)x\(lightBlock.height)\nnarrow=\(narrow.width)x\(narrow.height)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr08b-highlight-receipt.txt"))
    }
}
#endif
