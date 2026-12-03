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

#if os(macOS)
// Reuse the exact admitted placement fixture and pixel evidence helpers.
// New tests are appended; all preceding witness bytes remain untouched.

@Test @MainActor func nr09bIntegratedRecursiveRendererPreservesHierarchyWidthsAndPaint() throws {
    _ = NSApplication.shared
    let source = "# Root\n\n> Intro\n>\n> 8. First item has a long paragraph with enough ordinary words to wrap across several lines at a narrow reading width.\n>    - nested bullet\n> 9. Second item retains its original role path.\n>\n> > inner quote\n"
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let selected = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selected))
    let wide = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 520))
    let narrow = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 240))
    for (prepared, width) in [(wide, 520.0), (narrow, 240.0)] {
        #expect(prepared.revision == display.revision && prepared.selection == selected)
        #expect(prepared.root == plan.root)
        var pending: [(SemanticBlockSequenceID, Double)] = [(plan.root, width)]
        var seenSequences = Set<SemanticBlockSequenceID>()
        var seenBlocks = Set<PreparedNodeID>()
        var quotes = 0, lists = 0, paragraphs = 0, headings = 0
        while let (id, expectedWidth) = pending.popLast() {
            try #require(seenSequences.insert(id).inserted)
            let semantic = try #require(plan.sequence(id))
            let native = try #require(prepared.sequence(id))
            #expect(native.id == semantic.id && native.parent == semantic.parent)
            #expect(native.containerBlockID == semantic.containerBlockID)
            #expect(native.breadcrumbs == semantic.breadcrumbs)
            #expect(native.availableWidth == expectedWidth)
            #expect(native.blocks.map(\.id) == semantic.blocks.map(\.id))
            for (entry, original) in zip(native.blocks, semantic.blocks) {
                #expect(seenBlocks.insert(entry.id).inserted)
                #expect(entry.rolePath == original.rolePath && entry.block.id == original.block.id)
                #expect(entry.id.revision == display.revision)
                switch (entry.content, original.content) {
                case (.quote(let placement), .quote(let geometry, let sequence)):
                    quotes += 1
                    #expect(placement.geometry == geometry && placement.sequence == sequence)
                    #expect(placement.availableWidth == expectedWidth)
                    #expect(placement.childWidth == expectedWidth - geometry.paddingStart - geometry.paddingEnd)
                    pending.append((sequence, placement.childWidth))
                case (.list(let placement), .list(let geometry, let sequences)):
                    lists += 1
                    #expect(placement.geometry == geometry)
                    #expect(placement.availableWidth == expectedWidth)
                    #expect(placement.items.map(\.sequence) == sequences)
                    #expect(placement.items.map(\.id) == geometry.items.map(\.id))
                    #expect(placement.childWidth + placement.effectiveIndent == expectedWidth)
                    pending.append(contentsOf: sequences.map { ($0, placement.childWidth) })
                case (.paragraph(let leaf), .leaf):
                    paragraphs += 1
                    guard case .paragraph(let originalText) = original.block.content else {
                        Issue.record("Expected original paragraph"); continue
                    }
                    #expect(leaf.vertical.blockID == entry.id)
                    #expect(leaf.vertical.paint.revision == display.revision)
                    #expect(leaf.vertical.paint.selection == selected)
                    #expect(leaf.vertical.paint.text.accessibleText == originalText.plainText)
                case (.heading(let leaf), .leaf):
                    headings += 1
                    #expect(leaf.blockID == entry.id && leaf.headingLevel == 1)
                    #expect(leaf.paint.revision == display.revision)
                default:
                    Issue.record("Unexpected native disposition in fully admitted fixture")
                }
            }
        }
        #expect(quotes == 2 && lists == 2 && headings == 1 && paragraphs >= 5)
    }
    let wideImage = try placementImage(NativeSemanticSequenceView(preparation: wide))
    let narrowImage = try placementImage(NativeSemanticSequenceView(preparation: narrow))
    #expect(wideImage.width == 520 && narrowImage.width == 240)
    #expect(narrowImage.height > wideImage.height)
    for image in [wideImage, narrowImage] {
        let pixels = try PlacementPixels(image)
        #expect(pixels.bounds(0xFF0000).width >= 3)
        #expect(pixels.bounds(0x663311) != .zero)
        #expect(pixels.bounds(0xCCDDEE) != .zero)
    }
    #expect(Array(display.document.source.utf8) == Array(source.utf8))
    try retainPlacementPNG(wideImage, name: "integrated-wide")
    try retainPlacementPNG(narrowImage, name: "integrated-narrow")
}

@Test @MainActor func nr09bIntegratedRecursiveRendererRoutesExactAttachmentsAndRetainsFallbackLeaves() throws {
    _ = NSApplication.shared
    let source = """
    # Document

    > ![badge](asset.png) and $x$

    | Formula | Other |
    | --- | --- |
    | $y$ | literal |

    ```mermaid
    graph LR
    A --> B
    ```

    ---

    <div>inert html</div>
    """
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(
        source, mathRecognition: .enabledIncludingTableCells))
    let selection = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selection))
    let root = try #require(plan.sequence(plan.root))
    let quote = try #require(root.blocks.first { if case .quote = $0.content { true } else { false } })
    let quoteID = SemanticBlockSequenceID.quote(quote.id)
    let quoteSequence = try #require(plan.sequence(quoteID))
    let paragraph = try #require(quoteSequence.blocks.first)
    guard case .paragraph(let text) = paragraph.block.content else {
        Issue.record("Expected quoted paragraph"); return
    }
    let imageRun = try #require(text.runs.first { $0.role == .imageFallback })
    let inlineMath = try #require(text.runs.first { $0.role == .mathInline })
    let table = try #require(root.blocks.first { if case .table = $0.block.content { true } else { false } })
    guard case .table(let rawTable) = table.block.content else {
        Issue.record("Expected actual typed table"); return
    }
    let cell = try #require(rawTable.rows.dropFirst().first?.cells.first)
    let tableMath = try #require(cell.content.runs.first { $0.role == .mathInline })
    func art(_ color: Color, label: String) throws -> NativeInlineAttachment {
        let metrics = try #require(InlineAttachmentMetrics(width: 40, ascent: 24, descent: 6))
        return try #require(NativeInlineAttachment(metrics: metrics,
            artwork: Image(size: CGSize(width: 40, height: 30)) { cg in
                cg.fill(Path(CGRect(x: 0, y: 0, width: 40, height: 30)), with: .color(color))
            }, accessibilityLabel: label))
    }
    let bindings = [
        imageRun.id: try art(Color(.sRGB, red: 0, green: 1, blue: 0), label: "badge"),
        inlineMath.id: try art(Color(.sRGB, red: 0, green: 0, blue: 1), label: "$x$"),
        tableMath.id: try art(Color(.sRGB, red: 0, green: 0, blue: 1), label: "$y$")
    ]
    let prepared = try #require(try NativeSemanticSequenceRenderer.prepare(
        plan, availableWidth: 520, attachments: bindings))
    let nativeRoot = try #require(prepared.sequence(prepared.root))
    #expect(nativeRoot.blocks.map(\.id) == root.blocks.map(\.id))
    let nested = try #require(prepared.sequence(quoteID))
    let leaf = try #require(nested.blocks.first)
    guard case .paragraph(let actual) = leaf.content else {
        Issue.record("Expected semantic paragraph"); return
    }
    #expect(actual.vertical.paint.text.attachmentCount == 2)
    #expect(actual.vertical.paint.text.accessibleText == "badge and $x$")
    let nativeTable = try #require(nativeRoot.blocks.first { $0.id == table.id })
    guard case .table(let measured) = nativeTable.content else {
        Issue.record("Expected measured semantic table"); return
    }
    let measuredCell = try #require(measured.rows.dropFirst().first?.cells.first)
    #expect(measuredCell.id == cell.id)
    #expect(measuredCell.paint.text.attachmentCount == 1)
    #expect(measuredCell.paint.text.accessibleText == "$y$")
    var fallbackCount = 0
    for entry in nativeRoot.blocks {
        switch entry.content {
        case .legacy(let block, let reason):
            fallbackCount += 1
            #expect(block.id == entry.id && reason == .deferredSemanticLeaf)
            switch (entry.block.content, block.content) {
            case (.code(let original), .code(let retained)):
                #expect(original.literal == retained.literal && original.info == retained.info)
            case (.thematicBreak, .thematicBreak): break
            case (.deferred(let original), .deferred(let retained)):
                #expect(original == retained.preview)
            default: Issue.record("Unexpected fallback disposition")
            }
        default: break
        }
    }
    #expect(fallbackCount == 3)
    let image = try placementImage(NativeSemanticSequenceView(preparation: prepared))
    let pixels = try PlacementPixels(image)
    #expect(pixels.bounds(0x00FF00) != .zero && pixels.bounds(0x0000FF) != .zero)
    try retainPlacementPNG(image, name: "integrated-rich")

    // Removing host bindings re-prepares the same semantic plan; no old
    // art survives and the source-backed fallback remains.
    let unbound = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 520))
    let unboundQuote = try #require(unbound.sequence(quoteID))
    let unboundLeaf = try #require(unboundQuote.blocks.first)
    guard case .paragraph(let fallback) = unboundLeaf.content else {
        Issue.record("Expected source fallback paragraph"); return
    }
    #expect(fallback.vertical.paint.text.attachmentCount == 0)
    #expect(fallback.vertical.paint.text.accessibleText == text.plainText)
    #expect(unbound.revision == prepared.revision)
    #expect(Array(display.document.source.utf8) == Array(source.utf8))
}

@Test @MainActor func nr09bIntegratedRecursiveRendererRefusesInvalidWidthForeignBindingAndUnsupportedCompound() throws {
    _ = NSApplication.shared
    let source = "8. first\n9. second\n\n| A | B |\n| --- | --- |\n| x | y |\n"
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let selected = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selected))
    // Positive control prevents a universally nil implementation passing.
    let valid = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 320))
    #expect(valid.revision == display.revision)
    #expect(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 0) == nil)
    #expect(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: .infinity) == nil)
    #expect(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 1) == nil)
    let inside = try placementSelection(position: .inside)
    let insidePlan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: inside))
    #expect(try NativeSemanticSequenceRenderer.prepare(insidePlan, availableWidth: 320) == nil)

    let foreign = PreparedDisplayDocument(try MarkdownPreparer().prepare("![foreign](x.png)"))
    let foreignBlock = try #require(foreign.blocks.first)
    guard case .paragraph(let foreignText) = foreignBlock.content else {
        Issue.record("Expected foreign image"); return
    }
    let foreignRun = try #require(foreignText.runs.first)
    let metrics = try #require(InlineAttachmentMetrics(width: 20, ascent: 15, descent: 5))
    let art = try #require(NativeInlineAttachment(metrics: metrics,
        artwork: Image(size: CGSize(width: 20, height: 20)) { _ in },
        accessibilityLabel: "foreign"))
    #expect(throws: InlineAttachmentBindingError.unknownOccurrence(foreignRun.id)) {
        try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 320, attachments: [foreignRun.id: art])
    }
    #expect(valid.sequence(.document(foreign.revision)) == nil)

    let legacySelection = try placementSelection(profile: .markdownV1)
    let legacyPlan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: legacySelection))
    let legacy = try #require(try NativeSemanticSequenceRenderer.prepare(legacyPlan, availableWidth: 320))
    let root = try #require(legacy.sequence(legacy.root))
    let table = try #require(root.blocks.first { if case .table = $0.block.content { true } else { false } })
    guard case .legacy(let retained, let reason) = table.content,
          case .table = retained.content else {
        Issue.record("V1 table must retain explicit legacy disposition"); return
    }
    #expect(retained.id == table.id && reason == .legacyTableProfile)
}
#endif

#if os(macOS)
// NR09B.6c.2c.1: same-width structural focus on one exact preparation.
// All original integrated renderer and placement witnesses are retained.

@Test @MainActor func nr09bFocusedSequenceReusesRootAndActualNestedContent() throws {
    _ = NSApplication.shared
    let source = "# Root\n\n> Intro\n>\n> 8. Focused item with enough ordinary words to wrap at this width.\n> 9. Sibling item\n"
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(source))
    let selected = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selected))
    let prepared = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 420))
    let root = try #require(prepared.sequence(prepared.root))
    let rootView = NativeSemanticSequenceView(preparation: prepared)
    #expect(rootView.sequenceID == prepared.root)
    let focusedRoot = try #require(NativeSemanticSequenceView(
        preparation: prepared, focusing: prepared.root))
    #expect(focusedRoot.sequenceID == prepared.root)
    let rootImage = try placementImage(rootView)
    let rootFocusImage = try placementImage(focusedRoot)
    let rootPixels = try PlacementPixels(rootImage)
    let rootFocusPixels = try PlacementPixels(rootFocusImage)
    #expect(rootImage.width == rootFocusImage.width && rootImage.height == rootFocusImage.height)
    #expect(rootPixels.bytes == rootFocusPixels.bytes)

    let quote = try #require(root.blocks.first { if case .quote = $0.content { true } else { false } })
    guard case .quote(let quotePlacement) = quote.content else {
        Issue.record("Expected original quote"); return
    }
    let quoteSequence = try #require(prepared.sequence(quotePlacement.sequence))
    let list = try #require(quoteSequence.blocks.first { if case .list = $0.content { true } else { false } })
    guard case .list(let listPlacement) = list.content else {
        Issue.record("Expected ordered list"); return
    }
    let item = try #require(listPlacement.items.first)
    let actual = try #require(prepared.sequence(item.sequence))
    let view = try #require(NativeSemanticSequenceView(preparation: prepared, focusing: item.sequence))
    #expect(view.sequenceID == item.sequence)
    #expect(view.preparation.revision == display.revision && view.preparation.selection == selected)
    let focused = try #require(view.preparation.sequence(view.sequenceID))
    #expect(focused.breadcrumbs == [prepared.root, quotePlacement.sequence, item.sequence])
    #expect(focused.parent == quoteSequence.id && focused.containerBlockID == list.id)
    #expect(focused.blocks.map(\.id) == actual.blocks.map(\.id))
    #expect(focused.availableWidth == listPlacement.childWidth)
    try #require(focused.blocks.count == 1)
    let leaf = try #require(focused.blocks.first)
    #expect(leaf.rolePath == [.body, .quote, .orderedList, .listItem, .paragraph])
    guard case .paragraph(let paragraph) = leaf.content else {
        Issue.record("Expected original semantic paragraph"); return
    }
    #expect(paragraph.vertical.blockID == leaf.id)
    #expect(paragraph.vertical.paint.selection == selected)
    let expected = try placementImage(
        NativeSemanticParagraphView(preparation: paragraph)
            .frame(width: CGFloat(focused.availableWidth), alignment: .leading))
    let image = try placementImage(view)
    let pixels = try PlacementPixels(image)
    let expectedPixels = try PlacementPixels(expected)
    #expect(abs(Double(image.width) - focused.availableWidth) <= 1)
    #expect(image.width == expected.width && image.height == expected.height)
    #expect(pixels.bytes == expectedPixels.bytes)
    #expect(pixels.bounds(0x663311) != .zero)
    #expect(pixels.bounds(0xFF0000) == .zero && pixels.bounds(0xCCDDEE) == .zero)
    #expect(rootPixels.bounds(0xFF0000) != .zero && rootPixels.bounds(0xCCDDEE) != .zero)
    #expect(image.height < rootImage.height)
    let restored = try placementImage(rootView)
    let restoredPixels = try PlacementPixels(restored)
    #expect(restoredPixels.bytes == rootPixels.bytes)
    #expect(Array(display.document.source.utf8) == Array(source.utf8))
    try retainPlacementPNG(rootImage, name: "focus-root")
    try retainPlacementPNG(image, name: "focus-item")
}

@Test @MainActor func nr09bFocusedSequenceKeepsAdmittedAttachmentsAndCurrentPreparation() throws {
    _ = NSApplication.shared
    let source = "# Outside\n\n> ![badge](asset.png) and $x$\n"
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(source, mathRecognition: .enabled))
    let selected = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selected))
    let root = try #require(plan.sequence(plan.root))
    let quote = try #require(root.blocks.first { if case .quote = $0.content { true } else { false } })
    let target = SemanticBlockSequenceID.quote(quote.id)
    let raw = try #require(plan.sequence(target))
    let entry = try #require(raw.blocks.first)
    guard case .paragraph(let projection) = entry.block.content else {
        Issue.record("Expected quoted inline sequence"); return
    }
    let imageRun = try #require(projection.runs.first { $0.role == .imageFallback })
    let mathRun = try #require(projection.runs.first { $0.role == .mathInline })
    func art(_ color: Color, label: String) throws -> NativeInlineAttachment {
        let metrics = try #require(InlineAttachmentMetrics(width: 40, ascent: 24, descent: 6))
        return try #require(NativeInlineAttachment(metrics: metrics,
            artwork: Image(size: CGSize(width: 40, height: 30)) { cg in
                cg.fill(Path(CGRect(x: 0, y: 0, width: 40, height: 30)), with: .color(color))
            }, accessibilityLabel: label))
    }
    let bindings = [
        imageRun.id: try art(Color(.sRGB, red: 0, green: 1, blue: 0), label: "badge"),
        mathRun.id: try art(Color(.sRGB, red: 0, green: 0, blue: 1), label: "$x$")
    ]
    let prepared = try #require(try NativeSemanticSequenceRenderer.prepare(plan,
        availableWidth: 420, attachments: bindings))
    let view = try #require(NativeSemanticSequenceView(preparation: prepared, focusing: target))
    let focused = try #require(view.preparation.sequence(view.sequenceID))
    let leaf = try #require(focused.blocks.first)
    guard case .paragraph(let paragraph) = leaf.content else {
        Issue.record("Expected prepared paragraph"); return
    }
    #expect(leaf.id == entry.id && leaf.rolePath == entry.rolePath)
    #expect(paragraph.vertical.paint.text.attachmentCount == 2)
    #expect(paragraph.vertical.paint.text.accessibleText == "badge and $x$")
    let bound = try placementImage(view)
    let boundPixels = try PlacementPixels(bound)
    #expect(boundPixels.bounds(0x00FF00) != .zero && boundPixels.bounds(0x0000FF) != .zero)
    #expect(boundPixels.bounds(0xFF0000) == .zero)
    // The full quote surface is not part of this focus. Compare against
    // the actual prepared leaf at the same width: tolerant RGB matching
    // can otherwise mistake antialiased foreground edges for surface ink.
    let direct = try placementImage(
        NativeSemanticParagraphView(preparation: paragraph)
            .frame(width: CGFloat(focused.availableWidth), alignment: .leading))
    let directPixels = try PlacementPixels(direct)
    #expect(bound.width == direct.width && bound.height == direct.height)
    #expect(boundPixels.bytes == directPixels.bytes)

    // Same semantic revision, new explicit native preparation: revoked
    // art and new width must be taken from this preparation, not old focus.
    let unbound = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 300))
    let current = try #require(NativeSemanticSequenceView(preparation: unbound, focusing: target))
    let currentSequence = try #require(current.preparation.sequence(current.sequenceID))
    let currentLeaf = try #require(currentSequence.blocks.first)
    guard case .paragraph(let fallback) = currentLeaf.content else {
        Issue.record("Expected fallback paragraph"); return
    }
    #expect(current.preparation.revision == view.preparation.revision)
    #expect(currentLeaf.id == leaf.id && currentLeaf.rolePath == leaf.rolePath)
    #expect(currentSequence.availableWidth == 284 && focused.availableWidth == 404)
    #expect(fallback.vertical.paint.text.attachmentCount == 0)
    #expect(fallback.vertical.paint.text.accessibleText == projection.plainText)
    let revoked = try placementImage(current)
    let revokedPixels = try PlacementPixels(revoked)
    #expect(revokedPixels.bounds(0x00FF00) == .zero && revokedPixels.bounds(0x0000FF) == .zero)
    #expect(abs(Double(revoked.width) - currentSequence.availableWidth) <= 1)
    #expect(paragraph.vertical.paint.text.attachmentCount == 2)
    try retainPlacementPNG(bound, name: "focus-bound")
    try retainPlacementPNG(revoked, name: "focus-revoked")
}

@Test @MainActor func nr09bFocusedSequenceRefusesForeignAndUnadmittedTargets() throws {
    _ = NSApplication.shared
    let source = "First[^b].\n\n> Quote\n\n| A | B |\n| --- | --- |\n| x | y |\n\n[^b]: Note.\n"
    let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(source,
        configuration: .init(extensions: .gfm, options: [.footnotes])))
    let selection = try placementSelection()
    let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selection))
    let prepared = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: 420))
    let root = try #require(prepared.sequence(prepared.root))
    let quote = try #require(root.blocks.first { if case .quote = $0.content { true } else { false } })
    let table = try #require(root.blocks.first { if case .table = $0.content { true } else { false } })
    let note = try #require(root.blocks.first {
        if case .deferred(let preview) = $0.block.content { return preview.kind == .footnote }
        return false
    })
    let valid = try #require(NativeSemanticSequenceView(
        preparation: prepared, focusing: .quote(quote.id)))
    #expect(valid.sequenceID == .quote(quote.id))
    #expect(NativeSemanticSequenceView(preparation: prepared, focusing: .quote(table.id)) == nil)
    #expect(NativeSemanticSequenceView(preparation: prepared, focusing: .listItem(quote.id)) == nil)
    #expect(NativeSemanticSequenceView(preparation: prepared, focusing: .footnote(note.id)) == nil)

    let foreign = PreparedDisplayDocument(try MarkdownPreparer().prepare(source,
        configuration: .init(extensions: .gfm, options: [.footnotes])))
    let foreignPlan = try #require(SemanticCompoundCompositionPlan.prepare(foreign, selection: selection))
    let foreignPreparation = try #require(try NativeSemanticSequenceRenderer.prepare(
        foreignPlan, availableWidth: 420))
    #expect(foreignPreparation.revision != prepared.revision)
    #expect(NativeSemanticSequenceView(preparation: prepared, focusing: foreignPreparation.root) == nil)
    #expect(NativeSemanticSequenceView(preparation: foreignPreparation, focusing: valid.sequenceID) == nil)
    #expect(NativeSemanticSequenceView(preparation: foreignPreparation, focusing: prepared.root) == nil)
    let rootView = try #require(NativeSemanticSequenceView(preparation: prepared, focusing: prepared.root))
    #expect(rootView.sequenceID == prepared.root)
    #expect(Array(display.document.source.utf8) == Array(source.utf8))
}
#endif
