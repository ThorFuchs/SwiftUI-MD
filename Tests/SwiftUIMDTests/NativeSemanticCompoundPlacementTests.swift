// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
import SwiftUIMD
import SwiftUIMDCore
import Testing
#if os(macOS)
import AppKit
import CoreGraphics

private typealias PC = SemanticStyleContract

private func placementSelection(profile: PC.ThemeRoleProfile = .markdownV2,
    position: PC.StyleMarkerPosition = .outside) throws -> SemanticStyleSelection {
    func px(_ n: Double) -> PC.ResolvedLength { .init(value: n, unit: .px)! }
    func color(_ hex: String) -> PC.ResolvedThemeColor { .init(hex: hex)! }
    let leading = PC.ResolvedLeading(ratio: 1.5)!
    func mode(_ mode: PC.ResolvedThemeColorMode) -> PC.ResolvedThemeMode {
        let paper = color("#FFFFFF"), ink = color("#111111")
        let accent = color("#FF0000"), fill = color("#CCDDEE")
        let styles: [PC.ResolvedSemanticStyle] = profile.roles.map { role in
            switch role {
            case .paper: return .init(role: role, foreground: paper)
            case .body: return .init(role: role, font: .systemSans, foreground: ink,
                size: px(20), layout: .init(leading: leading))
            case .paragraph: return .init(role: role, layout: .init(before: px(0), after: px(0)))
            case .quote: return .init(role: role, foreground: color("#225577"),
                surface: .solid(fill), layout: .init(before: px(4), after: px(6)))
            case .orderedList: return .init(role: role, layout: .init(
                before: px(4), after: px(6), indent: px(40), markerPosition: position))
            case .listItem: return .init(role: role, foreground: color("#663311"),
                layout: .init(itemSpacing: px(8)))
            case .taskListItem: return .init(role: role, layout: .init(itemSpacing: px(0)))
            case .strong: return .init(role: role, text: .init(weight: .bold))
            case .emphasis: return .init(role: role, text: .init(slant: .italic))
            case .unorderedMarker: return .init(role: role, font: .systemSans,
                foreground: accent, size: px(20), marker: .disc)
            case .orderedMarker: return .init(role: role, font: .monospace,
                foreground: accent, size: px(16), marker: .upperRoman)
            case .inlineCode: return .init(role: role, font: .monospace, size: px(15), surface: .solid(paper))
            case .thematicBreak: return .init(role: role, foreground: accent,
                layout: .init(before: px(0), after: px(8)))
            case .checkedMarker: return .init(role: role, foreground: accent, size: px(16), surface: .solid(fill))
            case .uncheckedMarker: return .init(role: role, foreground: accent, size: px(12), surface: .solid(fill))
            default: return .init(role: role)
            }
        }
        return .init(mode: mode, paper: paper, ink: ink, accent: accent, muted: ink, rule: accent,
            code: fill, layout: .init(leading: leading, measure: px(720), paragraphSpacing: px(20)), styles: styles)
    }
    let theme = PC.ResolvedDocumentTheme(identity: .init(
        id: UUID(uuidString: "5F0519A8-B116-4329-A017-AD3174A9A2BC")!, revision: 1,
        name: "NR09B.6c.2b native placement witness"), profile: profile,
        light: mode(.light), dark: mode(.dark), diagnostics: [])
    return try SemanticStyleSelection(snapshot: .init(encodedTheme: JSONEncoder().encode(theme)),
        mode: .light, adjustments: .init(textPercent: 100))
}

private struct PlacementPixels {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    init(_ image: CGImage) throws {
        let w = image.width, h = image.height
        try #require(w > 0 && h > 0 && w <= 4096 && h <= 4096)
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try data.withUnsafeMutableBytes { raw in
            let flags = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            let context = try #require(CGContext(data: raw.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: flags))
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        width = w; height = h; bytes = data
    }

    func bounds(_ rgb: UInt32) -> CGRect {
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                if bytes[i + 3] >= 250 &&
                    abs(Int(bytes[i]) - Int((rgb >> 16) & 255)) <= 10 &&
                    abs(Int(bytes[i + 1]) - Int((rgb >> 8) & 255)) <= 10 &&
                    abs(Int(bytes[i + 2]) - Int(rgb & 255)) <= 10 {
                    minX = min(minX, x); maxX = max(maxX, x)
                    minY = min(minY, y); maxY = max(maxY, y)
                }
            }
        }
        guard maxX >= minX && maxY >= minY else { return .zero }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }
}

@MainActor
private func placementImage<V: View>(_ view: V) throws -> CGImage {
    let renderer = ImageRenderer(content: view.fixedSize(horizontal: true, vertical: true)
        .background(Color.white).environment(\.colorScheme, .light)
        .environment(\.layoutDirection, .leftToRight))
    renderer.scale = 1
    renderer.isOpaque = true
    return try #require(renderer.cgImage)
}

private func retainPlacementPNG(_ image: CGImage, name: String) throws {
    guard let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] else { return }
    let dir = URL(fileURLWithPath: path, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
    try png.write(to: dir.appendingPathComponent("nr09b6c2b-" + name + ".png"), options: .atomic)
}

@Test @MainActor func nr09bNativeOutsideListPlacementConservesMarkersAndOneSharedGutter() throws {
    _ = NSApplication.shared
    let source = "8. first\n9. second\n10. third\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let block = try #require(doc.blocks.first)
    let context = SemanticRoleContextIndex(doc)
    let index = try #require(SemanticBlockSequenceIndex.prepare(doc))
    let selection = try placementSelection()
    let geometry = try #require(SemanticCompoundGeometry.list(block, context: context, selection: selection))
    let ids = index.childSequences(for: block.id)
    let placement = try #require(NativeSemanticCompoundPlacementRenderer.prepareList(
        geometry, itemSequences: ids, availableWidth: 240))
    #expect(placement.geometry == geometry)
    #expect(placement.items.map(\.sequence) == ids)
    #expect(placement.items.map(\.id) == geometry.items.map(\.id))
    #expect(placement.items.map { $0.marker.ordinaryLabel } == [
        .counter("VIII.", usedDecimalFallback: false),
        .counter("IX.", usedDecimalFallback: false),
        .counter("X.", usedDecimalFallback: false)])
    #expect(placement.markerGap == 9)
    #expect(placement.effectiveIndent >= geometry.indent)
    #expect(placement.childWidth + placement.effectiveIndent == 240)
    let image = try placementImage(NativeSemanticListPlacementView(preparation: placement) { _ in
        Rectangle().fill(Color(.sRGB, red: 0, green: 1, blue: 0)).frame(height: 32)
    })
    let pixels = try PlacementPixels(image)
    let child = pixels.bounds(0x00FF00), marker = pixels.bounds(0xFF0000)
    #expect(image.width == 240)
    #expect(marker != .zero && child != .zero)
    #expect(abs(child.minX - placement.effectiveIndent) <= 1)
    #expect(abs(child.width - placement.childWidth) <= 1)
    #expect(marker.maxX <= child.minX - 8)
    // All probe children are taller than their markers. Item gaps are
    // 0,8,8, outer spacing 4+6. No second stack spacing is permitted.
    #expect(abs(Double(image.height) - 122) <= 1)
    try retainPlacementPNG(image, name: "outside-list")
    #expect(NativeSemanticCompoundPlacementRenderer.prepareList(geometry,
        itemSequences: Array(ids.reversed()), availableWidth: 240) == nil)
    #expect(NativeSemanticCompoundPlacementRenderer.prepareList(geometry,
        itemSequences: ids, availableWidth: .infinity) == nil)
    #expect(NativeSemanticCompoundPlacementRenderer.prepareList(geometry,
        itemSequences: ids, availableWidth: 1) == nil)
    let insideSelection = try placementSelection(position: .inside)
    let inside = try #require(SemanticCompoundGeometry.list(block, context: context, selection: insideSelection))
    #expect(NativeSemanticCompoundPlacementRenderer.prepareList(inside,
        itemSequences: ids, availableWidth: 240) == nil)

    let tasks = PreparedDisplayDocument(try MarkdownPreparer().prepare("7. [x] done\n8. [ ] todo\n9. ordinary\n"))
    let taskBlock = try #require(tasks.blocks.first)
    let taskIndex = try #require(SemanticBlockSequenceIndex.prepare(tasks))
    for profile in [PC.ThemeRoleProfile.markdownV1, .markdownV2] {
        let selected = try placementSelection(profile: profile)
        let taskGeometry = try #require(SemanticCompoundGeometry.list(taskBlock,
            context: SemanticRoleContextIndex(tasks), selection: selected))
        let actual = try #require(NativeSemanticCompoundPlacementRenderer.prepareList(
            taskGeometry, itemSequences: taskIndex.childSequences(for: taskBlock.id), availableWidth: 240))
        #expect(actual.items.map { $0.geometry.checked } == [true, false, nil])
        #expect(actual.items.map { $0.marker.taskMarker } == taskGeometry.items.map(\.taskMarker))
        #expect((actual.items[0].marker.ordinaryLabel != nil) == (profile == .markdownV1))
    }
}

@Test @MainActor func nr09bNativeQuotePlacementOwnsRailSurfaceAndSpacingExactlyOnce() throws {
    _ = NSApplication.shared
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare("> content\n"))
    let block = try #require(doc.blocks.first)
    let geometry = try #require(SemanticCompoundGeometry.quote(block,
        context: SemanticRoleContextIndex(doc), selection: placementSelection()))
    let prepared = try #require(NativeSemanticCompoundPlacementRenderer.prepareQuote(
        geometry, sequence: .quote(block.id), availableWidth: 200))
    #expect(prepared.geometry == geometry)
    #expect(prepared.sequence == .quote(block.id))
    #expect(prepared.childWidth == 184)
    #expect(prepared.surface.paint == geometry.surface)
    let image = try placementImage(NativeSemanticQuotePlacementView(preparation: prepared) { _ in
        Rectangle().fill(Color(.sRGB, red: 0, green: 1, blue: 0)).frame(height: 20)
    })
    let pixels = try PlacementPixels(image)
    let rail = pixels.bounds(0xFF0000), surface = pixels.bounds(0xCCDDEE), child = pixels.bounds(0x00FF00)
    #expect(image.width == 200 && image.height == 46)
    #expect(rail.minX == 0 && rail.width == 3 && rail.height == 36)
    #expect(surface.width == 197 && surface.height == 36)
    #expect(child.minX == 16 && child.width == 184 && child.height == 20)
    #expect(child.midY == rail.midY)
    try retainPlacementPNG(image, name: "quote")
    #expect(NativeSemanticCompoundPlacementRenderer.prepareQuote(geometry,
        sequence: .document(doc.revision), availableWidth: 200) == nil)
    #expect(NativeSemanticCompoundPlacementRenderer.prepareQuote(geometry,
        sequence: .quote(block.id), availableWidth: 16) == nil)
}

@Test @MainActor func nr09bNativeRecursivePlacementRendersActualNestedSemanticLeaves() throws {
    _ = NSApplication.shared
    let source = "> 8. First item has a long paragraph with enough ordinary words to wrap across several lines at a narrow reading width.\n> 9. Second item retains its original role path.\n"
    let doc = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let index = try #require(SemanticBlockSequenceIndex.prepare(doc))
    let context = SemanticRoleContextIndex(doc)
    let selection = try placementSelection()
    let quoteBlock = try #require(doc.blocks.first)
    let quoteGeometry = try #require(SemanticCompoundGeometry.quote(quoteBlock, context: context, selection: selection))
    let quoteSequence = try #require(index.sequence(.quote(quoteBlock.id)))
    let listBlock = try #require(quoteSequence.blocks.first)
    let listGeometry = try #require(SemanticCompoundGeometry.list(listBlock, context: context, selection: selection))
    let ids = index.childSequences(for: listBlock.id)
    try #require(ids.count == 2)
    var leaves: [SemanticBlockSequenceID: NativeSemanticParagraphPreparation] = [:]
    for id in ids {
        let sequence = try #require(index.sequence(id))
        try #require(sequence.blocks.count == 1)
        let leaf = try #require(sequence.blocks.first)
        #expect(context.rolePath(for: leaf.id) == [.body, .quote, .orderedList, .listItem, .paragraph])
        let preparation = try #require(try NativeSemanticParagraphRenderer.prepare(leaf, context: context, selection: selection))
        #expect(preparation.vertical.blockID == leaf.id)
        #expect(preparation.vertical.paint.revision == doc.revision)
        leaves[id] = preparation
    }
    let preparedLeaves = leaves
    func render(width: Double) throws -> CGImage {
        let quote = try #require(NativeSemanticCompoundPlacementRenderer.prepareQuote(
            quoteGeometry, sequence: quoteSequence.id, availableWidth: width))
        let list = try #require(NativeSemanticCompoundPlacementRenderer.prepareList(
            listGeometry, itemSequences: ids, availableWidth: quote.childWidth))
        return try placementImage(NativeSemanticQuotePlacementView(preparation: quote) { _ in
            NativeSemanticListPlacementView(preparation: list) { sequence in
                if let leaf = preparedLeaves[sequence] {
                    NativeSemanticParagraphView(preparation: leaf)
                }
            }
        })
    }
    let wide = try render(width: 520), narrow = try render(width: 240)
    #expect(wide.width == 520 && narrow.width == 240)
    #expect(narrow.height > wide.height)
    for image in [wide, narrow] {
        let pixels = try PlacementPixels(image)
        #expect(pixels.bounds(0xFF0000).width >= 3)
        #expect(pixels.bounds(0x663311) != .zero)
    }
    #expect(Array(doc.document.source.utf8) == Array(source.utf8))
    try retainPlacementPNG(wide, name: "nested-wide")
    try retainPlacementPNG(narrow, name: "nested-narrow")
}
#endif
