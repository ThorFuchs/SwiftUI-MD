// SPDX-License-Identifier: Apache-2.0
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
@testable import SwiftUIMD
import SwiftUIMDCore
import Testing
#if os(macOS)
import AppKit
#endif

private func rasterData(width: Int = 240, height: Int = 120,
                        type: UTType = .png) throws -> Data {
    let context = try #require(CGContext(data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 0.95, green: 0.02, blue: 0.02, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let image = try #require(context.makeImage())
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data as CFMutableData,
        type.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, image, nil)
    #expect(CGImageDestinationFinalize(destination))
    return data as Data
}

private func formulaPDF() throws -> Data {
    let data = NSMutableData()
    let consumer = try #require(CGDataConsumer(data: data as CFMutableData))
    var box = CGRect(x: 0, y: 0, width: 40, height: 30)
    let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
    context.beginPDFPage(nil)
    context.setFillColor(CGColor(red: 0, green: 0, blue: 0.8, alpha: 1))
    context.fill(box)
    context.endPDFPage()
    context.closePDF()
    return data as Data
}

@Test @MainActor func rasterAdmissionBoundsAndAcceptsOnlyStillPNGJPEG() throws {
    let png = try NativeRasterImage(data: rasterData())
    #expect(png.pixelSize.width == 240 && png.pixelSize.height == 120)
    #expect(png.decodedBytes > 0)
    let jpeg = try NativeRasterImage(data: rasterData(type: .jpeg))
    #expect(jpeg.pixelSize == png.pixelSize)
    #expect(throws: NativeImageAdmissionError.encodedBudget) {
        try NativeRasterImage(data: Data())
    }
    #expect(throws: NativeImageAdmissionError.encodedBudget) {
        try NativeRasterImage(data: Data(count: 8 * 1024 * 1024 + 1))
    }
    #expect(throws: NativeImageAdmissionError.unsupportedFormat) {
        try NativeRasterImage(data: Data("<svg/>".utf8))
    }
    let oversized = try rasterData(width: 8193, height: 1)
    #expect(throws: NativeImageAdmissionError.invalidDimensions) {
        try NativeRasterImage(data: oversized)
    }
    let gif = try rasterData(width: 8, height: 8, type: .gif)
    #expect(throws: NativeImageAdmissionError.unsupportedFormat) {
        try NativeRasterImage(data: gif)
    }
}

@Test @MainActor func hostImagesComposeWithMathAndKeepUnauthorizedSourceVisible() throws {
    let source = "A ![badge](asset.png) and $x$.\n\n![cover](asset.png)\n\n![missing](https://example.org/missing.png)"
    let prepared = try MarkdownPreparer().prepare(source, mathRecognition: .enabled)
    let doc = NativeMarkdownRenderer.prepare(prepared)
    let key = try #require(MarkdownImageResourceKey("asset.png"))
    let asset = try NativeRasterImage(data: rasterData())
    let resources = try #require(NativeImageResources(source: source, images: [key: asset]))
    guard doc.blocks.count == 3,
          case .paragraph(let paragraph) = doc.blocks[0].content,
          case .paragraph(let standalone) = doc.blocks[1].content,
          case .paragraph(let missing) = doc.blocks[2].content else {
        Issue.record("Expected three paragraphs"); return
    }
    let occurrence = try #require(doc.richOccurrences.first)
    let request = try #require(RichArtifactRequest(content: occurrence.source))
    let formula = try NativeRichPDF(request: request, pdf: formulaPDF(), width: 40, height: 30, baseline: 22)
    let math = doc.prepareInlineMath(bindings: [occurrence.id: .ready(formula)])
    #expect(math.resolvedText(for: paragraph).attachmentCount == 1)
    let imageOnly = doc.prepareImages(resources: resources)
    #expect(imageOnly.inlineText(for: paragraph)?.attachmentCount == 1)
    let combined = doc.prepareImages(resources: resources, math: math)
    let resolved = try #require(combined.inlineText(for: paragraph))
    #expect(resolved.attachmentCount == 2)
    #expect(resolved.accessibleText == "A badge and $x$.")
    #expect(String(resolved.attributedString.characters) == "A [Image: badge] and $x$.")
    #expect(combined.inlineSequenceCount == 1)
    #expect(combined.standaloneCount == 1)
    #expect(combined.standaloneImage(for: standalone)?.label == "cover")
    #expect(combined.standaloneImage(for: missing) == nil)
    #expect(combined.inlineText(for: missing) == nil)
    #expect(missing.accessibleText == "[Image: missing]")
    #expect(doc.source == source)
    let otherStyle = NativeMarkdownRenderer.prepare(prepared, style: .system)
    guard case .paragraph(let other) = try #require(otherStyle.blocks.first).content else { return }
    #expect(otherStyle.revision == doc.revision)
    #expect(combined.inlineText(for: other) == nil)
    let changed = NativeMarkdownRenderer.prepare(try MarkdownPreparer().prepare(source + "\n\nChanged"))
    #expect(changed.prepareImages(resources: resources).standaloneCount == 0)
    #expect(changed.prepareImages(resources: resources).inlineSequenceCount == 0)
}

@Test @MainActor func imageCatalogReplacementAndNestedOccurrenceBudgetAreExplicit() throws {
    let source = "> ![cover](a.png)\n\n- item ![inline](a.png)\n\n" +
        Array(repeating: "![cover](a.png)", count: 33).joined(separator: "\n\n")
    let doc = NativeMarkdownRenderer.prepare(try MarkdownPreparer().prepare(source))
    let asset = try NativeRasterImage(data: rasterData())
    let key = try #require(MarkdownImageResourceKey("a.png"))
    let catalog = try #require(NativeImageResources(source: source, images: [key: asset]))
    let empty = try #require(NativeImageResources(source: source, images: [:]))
    let session = NativeImagePresentationSession()
    let old = NativeImagePresentationIdentity(document: doc.highlightIdentity,
        catalog: catalog.identity, math: nil)
    session.prepare(old, document: doc, resources: catalog, math: nil)
    let admitted = try #require(session.presentation(for: old))
    #expect(admitted.standaloneCount == 31)
    #expect(admitted.inlineSequenceCount == 1)
    let new = NativeImagePresentationIdentity(document: doc.highlightIdentity,
        catalog: empty.identity, math: nil)
    #expect(session.presentation(for: new) == nil)
    session.prepare(new, document: doc, resources: empty, math: nil)
    #expect(session.presentation(for: old) == nil)
    #expect(session.presentation(for: new)?.standaloneCount == 0)
    #expect(session.presentation(for: new)?.inlineSequenceCount == 0)
    let tooMany = Dictionary(uniqueKeysWithValues: try (0..<17).map { i in
        (try #require(MarkdownImageResourceKey("key-\(i)")), asset)
    })
    #expect(NativeImageResources(source: source, images: tooMany) == nil)
}

#if os(macOS)
@MainActor
private func captureMedia<V: View>(_ view: V, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content: view
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: width, alignment: .leading)
        .padding(12).background(Color.white)
        .environment(\.colorScheme, .light))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func redBounds(_ image: CGImage) throws -> CGRect {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else { return .zero }
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = buffer.bindMemory(to: UInt8.self)
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                if p[i] > 180 && p[i+1] < 70 && p[i+2] < 70 {
                    x0 = min(x0, x); x1 = max(x1, x)
                    y0 = min(y0, y); y1 = max(y1, y)
                }
            }
        }
        guard x1 >= x0, y1 >= y0 else { return .zero }
        return CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
}

@Test @MainActor func actualNativeImagesFitStandaloneAndReserveInlineGeometry() throws {
    let source = "![cover](a.png)\n\nBefore ![badge](a.png) after."
    let doc = NativeMarkdownRenderer.prepare(try MarkdownPreparer().prepare(source))
    let key = try #require(MarkdownImageResourceKey("a.png"))
    let resources = try #require(NativeImageResources(source: source,
        images: [key: try NativeRasterImage(data: rasterData())]))
    let presentation = doc.prepareImages(resources: resources)
    #expect(presentation.standaloneCount == 1)
    #expect(presentation.inlineSequenceCount == 1)
    let first = try #require(doc.blocks.first)
    let last = try #require(doc.blocks.last)
    let wide = try captureMedia(MarkdownBlockView(block: first).nativePreparedImages(presentation), width: 320)
    let narrow = try captureMedia(MarkdownBlockView(block: first).nativePreparedImages(presentation), width: 100)
    let inline = try captureMedia(MarkdownBlockView(block: last).nativePreparedImages(presentation), width: 320)
    let fallback = try captureMedia(MarkdownBlockView(block: last), width: 320)
    let a = try redBounds(wide), b = try redBounds(narrow), c = try redBounds(inline)
    #expect(abs(a.width - 240) <= 1 && abs(a.height - 120) <= 1)
    #expect(abs(b.width - 100) <= 1 && abs(b.height - 50) <= 1)
    #expect(abs(c.width - 96) <= 1 && abs(c.height - 48) <= 1)
    #expect(try redBounds(fallback) == .zero)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr08c-image-wide", wide), ("nr08c-image-narrow", narrow),
                              ("nr08c-image-inline", inline), ("nr08c-image-fallback", fallback)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let receipt = "wide=\(a.width)x\(a.height)\nnarrow=\(b.width)x\(b.height)\ninline=\(c.width)x\(c.height)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr08c-image-receipt.txt"))
    }
}
#endif

#if os(macOS)
@Test @MainActor func tableCatalogBindsInlineImagesAndConservesCurrentMath() throws {
    _ = NSApplication.shared
    let source = """
    | Mixed | Unauthorized |
    | --- | --- |
    | ![badge](asset.png) and $x$ | ![missing](other.png) |
    | ![alone](asset.png) | plain |
    """
    let prepared = try MarkdownPreparer().prepare(source, mathRecognition: .enabledIncludingTableCells)
    let doc = NativeMarkdownRenderer.prepare(prepared)
    let block = try #require(doc.blocks.first)
    guard case .table(let table) = block.content else {
        Issue.record("Expected a native GFM table"); return
    }
    #expect(table.rows.count == 3)
    let cells = table.rows.dropFirst().flatMap(\.cells)
    try #require(cells.count == 4)
    let mixed = cells[0].text
    let missing = cells[1].text
    let alone = cells[2].text
    #expect(doc.source.utf8.elementsEqual(source.utf8))
    #expect(doc.richOccurrences.count == 1)
    let occurrence = try #require(doc.richOccurrences.first)
    #expect(occurrence.source.source == "x")
    let request = try #require(RichArtifactRequest(content: occurrence.source))
    let pdf = try NativeRichPDF(request: request, pdf: formulaPDF(), width: 40, height: 30, baseline: 22)
    let math = doc.prepareInlineMath(bindings: [occurrence.id: .ready(pdf)])
    #expect(math.resolvedText(for: mixed).attachmentCount == 1)
    let key = try #require(MarkdownImageResourceKey("asset.png"))
    let asset = try NativeRasterImage(data: rasterData(width: 32, height: 16))
    let catalog = try #require(NativeImageResources(source: source, images: [key: asset]))
    let session = NativeImagePresentationSession()
    let identity = NativeImagePresentationIdentity(document: doc.highlightIdentity,
        catalog: catalog.identity, math: math.identity)
    session.prepare(identity, document: doc, resources: catalog, math: math)
    let combined = try #require(session.presentation(for: identity))
    #expect(combined.inlineSequenceCount == 2)
    #expect(combined.standaloneCount == 0)
    #expect(combined.inlineText(for: mixed)?.attachmentCount == 2)
    #expect(combined.inlineText(for: mixed)?.accessibleText == "badge and $x$")
    #expect(combined.inlineText(for: alone)?.attachmentCount == 1)
    #expect(combined.inlineText(for: missing) == nil)
    #expect(missing.accessibleText == "[Image: missing]")
    #expect(mixed.attachmentCount == 0)
    if let resolved = combined.inlineText(for: mixed) {
        #expect(String(resolved.attributedString.characters) == String(mixed.attributedString.characters))
        let actualIDs = Set(resolved.attachmentPresentation?.attachments.keys.map { $0 } ?? [])
        let plan = try #require(mixed.mathPlan)
        let expectedIDs = Set(plan.projection.runs.filter {
            $0.role == .imageFallback || $0.richSource != nil
        }.map(\.id))
        #expect(expectedIDs.count == 2)
        #expect(actualIDs == expectedIDs)
    }

    let fallback = try captureMedia(MarkdownBlockView(block: block)
        .nativeRichInlineMath(math), width: 440)
    let rendered = try captureMedia(MarkdownBlockView(block: block)
        .nativeRichInlineMath(math).nativePreparedImages(combined), width: 440)
    #expect(try redBounds(fallback) == .zero)
    let painted = try redBounds(rendered)
    #expect(painted.width > 0 && painted.height > 0)

    let otherStyle = NativeMarkdownRenderer.prepare(prepared, style: .system)
    guard case .table(let styled) = try #require(otherStyle.blocks.first).content else {
        Issue.record("Expected styled table"); return
    }
    #expect(combined.inlineText(for: styled.rows[1].cells[0].text) == nil)
    let changed = NativeMarkdownRenderer.prepare(
        try MarkdownPreparer().prepare(source + "\n\nChanged", mathRecognition: .enabledIncludingTableCells))
    #expect(changed.prepareImages(resources: catalog).inlineSequenceCount == 0)

    let empty = try #require(NativeImageResources(source: source, images: [:]))
    let revoked = NativeImagePresentationIdentity(document: doc.highlightIdentity,
        catalog: empty.identity, math: math.identity)
    #expect(session.presentation(for: revoked) == nil)
    session.prepare(revoked, document: doc, resources: empty, math: math)
    #expect(session.presentation(for: identity) == nil)
    let refused = try #require(session.presentation(for: revoked))
    #expect(refused.inlineSequenceCount == 0 && refused.standaloneCount == 0)
    #expect(math.resolvedText(for: mixed).attachmentCount == 1)
    let revokedImage = try captureMedia(MarkdownBlockView(block: block)
        .nativeRichInlineMath(math).nativePreparedImages(refused), width: 440)
    #expect(try redBounds(revokedImage) == .zero)

    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr09b-table-catalog-fallback", fallback),
                              ("nr09b-table-catalog-combined", rendered),
                              ("nr09b-table-catalog-revoked", revokedImage)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
    }
}

@Test @MainActor func tableCatalogSharesGlobalAttemptBudgetInSourceOrder() throws {
    let source = "| Image |\n| --- |\n| ![missing](missing.png) |\n" +
        Array(repeating: "| ![badge](asset.png) |", count: 32).joined(separator: "\n") +
        "\n\n![later](asset.png)"
    let doc = NativeMarkdownRenderer.prepare(try MarkdownPreparer().prepare(source))
    guard doc.blocks.count == 2, case .table(let table) = doc.blocks[0].content,
          case .paragraph(let later) = doc.blocks[1].content else {
        Issue.record("Expected table followed by paragraph"); return
    }
    let body = table.rows.dropFirst().flatMap(\.cells)
    try #require(body.count == 33)
    let key = try #require(MarkdownImageResourceKey("asset.png"))
    let asset = try NativeRasterImage(data: rasterData(width: 32, height: 16))
    let catalog = try #require(NativeImageResources(source: source, images: [key: asset]))
    let images = doc.prepareImages(resources: catalog)
    // Refused catalog lookups count as attempts, as in the existing traversal.
    let actual = body.map { images.inlineText(for: $0.text)?.attachmentCount ?? 0 }
    let expected = [0] + Array(repeating: 1, count: 31) + [0]
    #expect(actual == expected)
    #expect(images.inlineSequenceCount == 31)
    #expect(images.standaloneCount == 0)
    #expect(images.standaloneImage(for: later) == nil)
    #expect(doc.source.utf8.elementsEqual(source.utf8))
}
#endif
