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

@Test @MainActor func nativeNestedQuoteAndListRetainPreparedHierarchy() throws {
    let source = "> Intro\n>\n> 8. first\n>    - [x] done\n>    - [ ] todo\n> 9. second\n>\n> > inner\n"
    let doc = try MarkdownPreparer().prepare(source)
    let native = NativeMarkdownRenderer.prepare(doc)
    guard case .quote(let original) = try #require(doc.blocks.first).content,
          case .quote(let quote) = try #require(native.blocks.first).content else {
        Issue.record("Expected quote"); return
    }
    #expect(quote.placements.map(\.id) == original.map(\.id))
    let ordered = try #require(quote.placements.first { if case .list = $0.block.content { true } else { false } })
    guard case .list(let list) = ordered.block.content else { return }
    #expect(list.items.map(\.marker.text) == ["8.", "9."])
    let first = try #require(list.items.first)
    let nested = try #require(first.placements.first { if case .list = $0.block.content { true } else { false } })
    guard case .list(let tasks) = nested.block.content else { return }
    // Match the pinned parser's ordinary-item classification in this
    // quoted/nested witness, preserving the task-looking literal text.
    #expect(tasks.items.map(\.checked) == [nil, nil])
    let literals = tasks.items.compactMap { item -> String? in
        guard case .paragraph(let text)? = item.placements.first?.block.content else { return nil }
        return String(text.attributedString.characters)
    }
    #expect(literals == ["[x] done", "[ ] todo"])
    #expect(tasks.items.allSatisfy { $0.id.revision == doc.revision })
    #expect(native.revision == doc.revision)
    #expect(Array(native.source.utf8) == Array(source.utf8))
}

@Test @MainActor func nativeTightAndLooseListSpacingIsExplicit() throws {
    let doc = try MarkdownPreparer().prepare("- first\n- second\n\nOutside\n\n- first\n\n- second\n")
    let native = NativeMarkdownRenderer.prepare(doc)
    let lists = native.blocks.compactMap { block -> NativeListBlock? in
        if case .list(let list) = block.content { return list }
        return nil
    }
    #expect(lists.map(\.tight) == [true, false])
    #expect(lists.map { $0.items.map(\.gapBefore) } == [[0, 4], [0, 12]])
}

@Test @MainActor func nativeTableUsesExplicitHeaderAndBodyStylesAndCellIDs() throws {
    let source = "| Left | Center | Right |\n| :--- | :---: | ---: |\n| a | **b** | c |\n"
    let doc = try MarkdownPreparer().prepare(source)
    let h = Font.system(size: 19), b = Font.system(size: 16)
    let style = NativeMarkdownStyle(compounds: .init(
        tableHeader: .init(font: h), tableBody: .init(font: b)))
    let native = NativeMarkdownRenderer.prepare(doc, style: style)
    guard case .table(let raw) = try #require(doc.blocks.first).content,
          case .table(let table) = try #require(native.blocks.first).content else {
        Issue.record("Expected table"); return
    }
    #expect(table.alignments == [.left, .center, .right])
    #expect(table.rows.map(\.id) == raw.rows.map(\.id))
    #expect(table.rows.map { $0.cells.map(\.id) } == raw.rows.map { $0.cells.map(\.id) })
    #expect(table.rows.map(\.isHeader) == [true, false])
    guard table.rows.count == 2, table.rows[1].cells.count == 3 else {
        Issue.record("Unexpected geometry"); return
    }
    #expect(table.rows[0].cells.allSatisfy { $0.text.attributedString.runs.first?.swiftUI.font == h })
    #expect(table.rows[1].cells[0].text.attributedString.runs.first?.swiftUI.font == b)
    #expect(table.rows[1].cells[1].text.attributedString.runs.first?.swiftUI.font == b.weight(.bold))
    #expect(table.rows[1].cells.map { String($0.text.attributedString.characters) } == ["a", "b", "c"])
}

#if os(macOS)
@Test @MainActor func actualNativeTableGridHasSharedColumnsAndPhysicalAlignment() throws {
    _ = NSApplication.shared
    let source = """
    | X | X | X |
    | :--- | :---: | ---: |
    | wide column one | wide column two | wide column three |
    | a | b | c |
    """
    let doc = try MarkdownPreparer().prepare(source)
    let font = Font.system(size: 16, design: .monospaced)
    let ink = NativeInlineStyle(font: font, foreground: .white)
    let style = NativeMarkdownStyle(compounds: .init(
        tableHeader: ink, tableBody: ink, tableBorder: .black,
        tableHeaderBackground: .init(red: 1, green: 0, blue: 0),
        tableBodyBackground: .init(red: 0, green: 0, blue: 1),
        tableAlternateBackground: .init(red: 0, green: 1, blue: 0)))
    let native = NativeMarkdownRenderer.prepare(doc, style: style)
    let image = try renderCompound(native, width: 800)
    let pixels = try PixelWitness(image)
    let red = pixels.bestBands(.red)
    let blue = pixels.bestBands(.blue)
    let green = pixels.bestBands(.green)
    #expect(red.count == 3)
    #expect(red == blue)
    #expect(red == green)
    guard red.count == 3 else { return }
    let fractions = try red.map { try #require(pixels.inkCenter(in: $0, rowColor: .red)) }
    #expect(fractions[0] < 0.4)
    #expect((0.4...0.6).contains(fractions[1]))
    #expect(fractions[2] > 0.6)
    try writeEvidence([("nr04-grid-geometry", image)], receipt:
        "headerColumns=\(red)\nbodyColumns=\(blue)\nalternateColumns=\(green)\nheaderInkFractions=\(fractions)\n",
        receiptName: "nr04-grid-geometry.txt")
}

@Test @MainActor func actualNativeListMarkerColumnAlignsDifferentOrdinals() throws {
    _ = NSApplication.shared
    let doc = try MarkdownPreparer().prepare("8. first\n9. second\n10. third\n")
    let style = NativeMarkdownStyle(
        paragraph: .init(font: .system(size: 20, design: .monospaced)),
        compounds: .init(markerForeground: .init(red: 1, green: 0, blue: 0)))
    let native = NativeMarkdownRenderer.prepare(doc, style: style)
    let image = try renderCompound(native, width: 400)
    let pixels = try PixelWitness(image)
    let edges = pixels.markerRightEdges()
    #expect(edges.count == 3)
    guard let min = edges.min(), let max = edges.max() else { return }
    #expect(max - min <= 2)
    try writeEvidence([("nr04-marker-geometry", image)], receipt:
        "markerRightEdges=\(edges)\n", receiptName: "nr04-marker-geometry.txt")
}

@Test @MainActor func actualNativeCompoundDocumentRendersWideAndNarrow() throws {
    _ = NSApplication.shared
    let source = """
    # Compound blocks

    A document contains structure, not just text. These are the same prepared blocks at two widths.

    > **A native quotation** preserves the complete child sequence.
    >
    > > A nested quotation with *emphasis*.

    ## Ordered and nested lists

    8. First item
       - A nested bullet
       - [x] Qualified
       - [ ] Next step
    9. Another item with a long description that wraps naturally in a narrower reading column.
    10. Final item

    ## Native table

    | Component | Status | Count |
    | :--- | :---: | ---: |
    | Parser | **Ready** | 27 |
    | Native text | *Ready* | 21 |
    | Grid | `Native` | 3 |
    | Empty cell | | 0 |

    ---

    All original Markdown is retained.
    """
    let doc = try MarkdownPreparer().prepare(source)
    let native = NativeMarkdownRenderer.prepare(doc)
    let wide = try renderCompound(native, width: 660)
    let narrow = try renderCompound(native, width: 280)
    #expect(wide.width == 684)
    #expect(narrow.width == 304)
    #expect(narrow.height > wide.height)
    #expect(try PixelWitness(wide).hasDarkInk)
    #expect(try PixelWitness(narrow).hasDarkInk)
    try writeEvidence([("nr04-wide", wide), ("nr04-narrow", narrow)], receipt:
        "wide=\(wide.width)x\(wide.height)\nnarrow=\(narrow.width)x\(narrow.height)\nink=true\n",
        receiptName: "nr04-layout.txt")
}

@MainActor private func renderCompound(_ doc: NativeMarkdownDocument, width: CGFloat) throws -> CGImage {
    let renderer = ImageRenderer(content:
        MarkdownView(document: doc)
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

private func writeEvidence(_ images: [(String, CGImage)], receipt: String, receiptName: String) throws {
    guard let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] else { return }
    let url = URL(fileURLWithPath: path, isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    for (name, image) in images {
        let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try data.write(to: url.appendingPathComponent(name + ".png"), options: .atomic)
    }
    try Data(receipt.utf8).write(to: url.appendingPathComponent(receiptName), options: .atomic)
}

private struct PixelWitness {
    enum Ink { case red, blue, green, white, dark }
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(_ image: CGImage) throws {
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        try data.withUnsafeMutableBytes { raw in
            let context = try #require(CGContext(
                data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8,
                bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        width = w; height = h; bytes = data
    }

    func matches(_ x: Int, _ y: Int, _ ink: Ink) -> Bool {
        let i = (y * width + x) * 4
        let r = bytes[i], g = bytes[i + 1], b = bytes[i + 2]
        guard bytes[i + 3] > 200 else { return false }
        switch ink {
        case .red: return r > 200 && g < 80 && b < 80
        case .blue: return b > 200 && r < 80 && g < 80
        case .green: return g > 180 && r < 80 && b < 80
        case .white: return r > 230 && g > 230 && b > 230
        case .dark: return r < 160 && g < 160 && b < 160
        }
    }

    var hasDarkInk: Bool {
        for y in 0..<height {
            for x in 0..<width where matches(x, y, .dark) { return true }
        }
        return false
    }

    func bestBands(_ ink: Ink) -> [Range<Int>] {
        var best: [Range<Int>] = []
        var bestCount = 0
        for y in 0..<height {
            var ranges: [Range<Int>] = []
            var start: Int?
            for x in 0...width {
                if x < width && matches(x, y, ink) {
                    if start == nil { start = x }
                } else if let s = start {
                    ranges.append(s..<x); start = nil
                }
            }
            let count = ranges.reduce(0) { $0 + $1.count }
            if count > bestCount { bestCount = count; best = ranges }
        }
        return best
    }

    func inkCenter(in band: Range<Int>, rowColor: Ink) -> Double? {
        var xs: [Int] = []
        for y in 0..<height {
            // Restrict to the actual colored header row; no white page pixels.
            guard band.contains(where: { matches($0, y, rowColor) }) else { continue }
            for x in band where matches(x, y, .white) { xs.append(x) }
        }
        guard let lo = xs.min(), let hi = xs.max(), band.count > 0 else { return nil }
        return (Double(lo + hi) / 2 - Double(band.lowerBound)) / Double(band.count)
    }

    func markerRightEdges() -> [Int] {
        var edges: [Int] = []
        var edge: Int?
        var lastY = -10
        for y in 0..<height {
            guard let x = (0..<width).reversed().first(where: { matches($0, y, .red) }) else { continue }
            if y - lastY > 3, let prior = edge {
                edges.append(prior); edge = nil
            }
            edge = max(edge ?? x, x); lastY = y
        }
        if let edge { edges.append(edge) }
        return edges
    }
}
#endif
