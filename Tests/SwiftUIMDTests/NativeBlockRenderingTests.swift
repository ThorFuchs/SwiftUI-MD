// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import Testing
#if os(macOS)
import AppKit
import CoreGraphics
#endif

@Test @MainActor func nativeBlockDispatcherRetainsRevisionAndContent() throws {
    let source = "# Title\n\nA **paragraph**.\n\n```swift\nlet x = 1\n```\n\n---\n\n> quote\n"
    let document = try MarkdownPreparer().prepare(source)
    let native = NativeMarkdownRenderer.prepare(document)
    #expect(native.revision == document.revision)
    #expect(Array(native.source.utf8) == Array(source.utf8))
    #expect(native.blocks.map(\.id) == document.blocks.map(\.id))
    #expect(native.blocks.count == 5)
    guard native.blocks.count == 5,
          case .heading(let level, let title) = native.blocks[0].content,
          case .paragraph(let paragraph) = native.blocks[1].content,
          case .code(let code) = native.blocks[2].content,
          case .thematicBreak = native.blocks[3].content,
          case .quote(let quote) = native.blocks[4].content else {
        Issue.record("Native block dispatch mismatch"); return
    }
    #expect(level == 1)
    #expect(String(title.attributedString.characters) == "Title")
    #expect(String(paragraph.attributedString.characters) == "A paragraph.")
    #expect(code.literal == "let x = 1\n")
    #expect(code.info == "swift")
    #expect(quote.placements.count == 1)
    guard case .paragraph(let quoteText) = try #require(quote.placements.first).block.content else {
        Issue.record("Missing native quote paragraph"); return
    }
    #expect(String(quoteText.attributedString.characters) == "quote")
    let standalone = NativeMarkdownRenderer.prepare(BlockDisplayProjection(
        document.blocks[0], configuration: document.configuration))
    #expect(standalone.id == native.blocks[0].id)
    #expect(standalone.spacing == native.blocks[0].spacing)
}

@Test @MainActor func nativeStylesProjectAllSixHeadingLevelsWithoutReparsing() throws {
    let document = try MarkdownPreparer().prepare("# A\n\n## B\n\n### C\n\n#### D\n\n##### E\n\n###### F\n\nBody")
    let fonts = [31, 27, 23, 19, 17, 15].map { Font.system(size: CGFloat($0)) }
    let styles = fonts.map { NativeInlineStyle(font: $0) }
    let headings = NativeHeadingStyles(h1: styles[0], h2: styles[1], h3: styles[2],
                                       h4: styles[3], h5: styles[4], h6: styles[5])
    let native = NativeMarkdownRenderer.prepare(document, style: .init(headings: headings))
    let other = NativeMarkdownRenderer.prepare(document, style: .system)
    #expect(native.revision == other.revision)
    #expect(native.blocks.map(\.id) == other.blocks.map(\.id))
    #expect(native.blocks.count == 7)
    for (index, block) in native.blocks.prefix(6).enumerated() {
        guard case .heading(let level, let value) = block.content else {
            Issue.record("Expected heading"); continue
        }
        #expect(level == index + 1)
        #expect(value.attributedString.runs.first?.swiftUI.font == fonts[index])
    }
}

#if os(macOS)
@Test @MainActor func actualNativeSiblingSpacingMatchesContract() throws {
    _ = NSApplication.shared
    let document = try MarkdownPreparer().prepare("---\n\n---\n")
    let spacing = try #require(BlockSpacing(before: 12, after: 8))
    let s = NativeBlockSpacings(paragraph: .zero, heading: .zero, code: .zero,
                                rule: spacing, deferred: .zero)
    func render(_ policy: BlockSpacingPolicy) throws -> CGImage {
        let native = NativeMarkdownRenderer.prepare(
            document, style: .init(ruleForeground: .black, spacings: s, spacingPolicy: policy))
        return try renderBlockDocument(native, width: 200)
    }
    let collapsed = try render(.collapsed)
    let additive = try render(.additive)
    // Two 1-point rules, one interior gap, 24-point host padding.
    #expect(collapsed.height == 38)
    #expect(additive.height == 46)
    #expect(collapsed.width == 224)
}

@Test @MainActor func actualNativeDocumentRendersAtTwoWidthsAndStyles() throws {
    _ = NSApplication.shared
    let source = """
    # A native document

    The **document** is the primary abstraction, not the *editor*. A single native text layout preserves `inline code`, ~~old text~~ and Unicode: λ, café, Ελληνικά, العربية.

    ## Native typography

    The same prepared document is displayed at two widths. Nothing is reparsed when the width changes.

    ```swift
    let document = try MarkdownPreparer().prepare(source)
    let native = NativeMarkdownRenderer.prepare(document)
    ```

    ---

    ### Beyond the first slice

    > This quote is rendered using the native block sequence.

    The original source remains available.
    """
    let doc = try MarkdownPreparer().prepare(source)
    let native = NativeMarkdownRenderer.prepare(doc, style: .editorial)
    let system = NativeMarkdownRenderer.prepare(doc, style: .system)
    let wide = try renderBlockDocument(native, width: 620)
    let narrow = try renderBlockDocument(native, width: 260)
    let alternate = try renderBlockDocument(system, width: 620)
    #expect(wide.width == 644)
    #expect(narrow.width == 284)
    #expect(alternate.width == wide.width)
    #expect(narrow.height > wide.height)
    for image in [wide, narrow, alternate] {
        #expect(try documentHasInk(image))
    }
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, image) in [("wide", wide), ("narrow", narrow), ("system", alternate)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: url.appendingPathComponent("nr03-\(name).png"), options: .atomic)
        }
        let receipt = "wide=\(wide.width)x\(wide.height)\nnarrow=\(narrow.width)x\(narrow.height)\nsystem=\(alternate.width)x\(alternate.height)\nink=true\n"
        try Data(receipt.utf8).write(to: url.appendingPathComponent("nr03-layout.txt"), options: .atomic)
    }
}

@MainActor private func renderBlockDocument(_ document: NativeMarkdownDocument, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content:
        MarkdownView(document: document)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width, alignment: .leading)
            .padding(12)
            .background(Color.white)
            .environment(\.colorScheme, .light)
    )
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func documentHasInk(_ image: CGImage) throws -> Bool {
    let width = image.width, height = image.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    return try bytes.withUnsafeMutableBytes { raw in
        let ctx = try #require(CGContext(
            data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = raw.bindMemory(to: UInt8.self)
        return stride(from: 0, to: pixels.count, by: 4).contains { i in
            pixels[i] < 180 && pixels[i + 1] < 180 && pixels[i + 2] < 180 && pixels[i + 3] > 200
        }
    }
}
#endif
