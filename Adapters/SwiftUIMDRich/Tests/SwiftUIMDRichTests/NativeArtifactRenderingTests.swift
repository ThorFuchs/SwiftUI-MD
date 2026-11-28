// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import Foundation
import AppKit
import CoreGraphics
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDRich
import Testing

@MainActor
private func render<V: View>(_ content: V, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content:
        content.fixedSize(horizontal: false, vertical: true)
            .frame(width: width, alignment: .leading)
            .padding(12)
            .background(Color.white)
            .environment(\.colorScheme, .light))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func hasInk(_ image: CGImage) throws -> Bool {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else { return false }
    var pixels = [UInt8](repeating: 0, count: w * h * 4)
    return try pixels.withUnsafeMutableBytes { raw in
        let context = try #require(CGContext(data: raw.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = raw.bindMemory(to: UInt8.self)
        return stride(from: 0, to: p.count, by: 4).contains { p[$0] < 180 && p[$0+1] < 180 && p[$0+2] < 180 }
    }
}

@Test @MainActor func actualKaTeXArtworkDrawsThroughNativeBlockAndNR06Attachment() async throws {
    _ = NSApplication.shared
    let provider = LegacyRichProvider()
    let formula = #"\frac{x^2+1}{y-1}"#
    let source = "```math\n" + formula + "\n```"
    let prepared = try MarkdownPreparer().prepare(source)
    let document = NativeMarkdownRenderer.prepare(prepared)
    let occurrence = try #require(document.richOccurrences.first)
    let display = try #require(RichArtifactRequest(content: occurrence.source))
    let art = try await provider.render(display)
    let blockImage = try render(MarkdownView(document: document).nativeRichArtifacts([occurrence.id: .ready(art)]), width: 340)
    #expect(try hasInk(blockImage))

    // Explicit host binding witness only, NOT a production math grammar.
    let fixture = try MarkdownPreparer().prepare("Before ![formula](/synthetic) and again ![formula](/synthetic) after.")
    guard case .paragraph(let runs) = try #require(fixture.blocks.first).content else {
        Issue.record("Expected explicit attachment fixture"); return
    }
    let projection = InlineTextProjection(runs, configuration: fixture.configuration)
    let ids = projection.runs.filter { $0.role == .imageFallback }.map(\.id)
    #expect(ids.count == 2)
    let inline = try #require(RichArtifactRequest(content: .init(kind: .mathInline, source: formula)))
    let inlineArt = try await provider.render(inline)
    let attachment = try inlineArt.inlineAttachment(label: formula)
    let text = try NativeInlineTextRenderer.prepare(projection, style: .init(font: .system(size: 18), foreground: .black),
        attachments: Dictionary(uniqueKeysWithValues: ids.map { ($0, attachment) }))
    #expect(text.attachmentCount == 2)
    let wide = try render(MarkdownInlineView(content: text), width: 500)
    let narrow = try render(MarkdownInlineView(content: text), width: 145)
    #expect(narrow.height > wide.height)
    #expect(try hasInk(wide))
    #expect(try hasInk(narrow))
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_RICH_EVIDENCE_DIR"] {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, image) in [("nr07-native-block", blockImage), ("nr07-native-inline-wide", wide), ("nr07-native-inline-narrow", narrow)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: url.appendingPathComponent(name + ".png"))
        }
    }
}
#endif
