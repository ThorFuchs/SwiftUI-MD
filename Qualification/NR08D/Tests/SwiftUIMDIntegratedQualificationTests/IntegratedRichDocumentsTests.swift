// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDHighlight
import SwiftUIMDRich
import SwiftUIMDIntegratedQualification
import Testing

private enum IntegrationFailure: Error {
    case missingDocument, wrongHierarchy, missingHighlight
}

/// Drive the same three production sessions used by the source-driven
/// view. Snapshots below exercise the shared native prepared binders.
/// This is deliberately not a claim about interactive SwiftUI task timing.
@MainActor
private final class IntegratedHarness {
    let rich = LegacyRichProvider()
    let analyzer = CodeHighlightPreparation()
    let richSession = NativeRichDocumentSession()
    let codeSession = NativeCodeHighlightSession()
    let imageSession = NativeImagePresentationSession()

    func request(_ source: String, style: NativeMarkdownStyle = .editorial,
                 appearance: RichArtifactAppearance = .light) -> RichDocumentIdentity {
        .init(markdown: .init(source: .init(source, mathRecognition: .enabled), style: style),
              appearance: appearance, mathPointSize: 18, provider: ObjectIdentifier(rich))
    }

    func document(_ key: RichDocumentIdentity) throws -> NativeMarkdownDocument {
        guard case .ready(let document) = richSession.native.phase(for: key.markdown) else {
            throw IntegrationFailure.missingDocument
        }
        return document
    }

    func highlight(_ document: NativeMarkdownDocument, theme: NativeCodeTheme) async throws
        -> (CodeProjectionIdentity, NativeCodeHighlightPresentation) {
        let analysis = CodeAnalysisIdentity(revision: document.revision,
            provider: ObjectIdentifier(analyzer))
        await codeSession.analyze(analysis, document: document, provider: analyzer)
        let stamp = try #require(codeSession.snapshotID(for: analysis))
        let key = CodeProjectionIdentity(analysis: analysis, snapshot: stamp,
            document: document.highlightIdentity, theme: theme)
        codeSession.project(key, document: document)
        return (key, try #require(codeSession.value(for: key)))
    }

    func images(_ document: NativeMarkdownDocument, resources: NativeImageResources,
                math: NativeInlineMathPresentation?) throws
        -> (NativeImagePresentationIdentity, NativeDocumentImagePresentation) {
        let key = NativeImagePresentationIdentity(document: document.highlightIdentity,
            catalog: resources.identity, math: math?.identity)
        imageSession.prepare(key, document: document, resources: resources, math: math)
        return (key, try #require(imageSession.presentation(for: key)))
    }
}

private struct FixtureBlocks {
    let mixed: NativeInlineText
    let cover: NativeInlineText
    let nested: NativeInlineText
    let swift: NativeMarkdownBlock
    let python: NativeMarkdownBlock
    let diagram: NativeMarkdownBlock
    let invalid: NativeInlineText
    let unsupported: NativeCodeBlock
    let missing: NativeInlineText
    let link: NativeInlineText

    init(_ document: NativeMarkdownDocument) throws {
        let blocks = document.blocks
        guard blocks.count == 13,
              case .heading = blocks[0].content,
              case .paragraph(let mixed) = blocks[1].content,
              case .paragraph(let cover) = blocks[2].content,
              case .mathDisplay = blocks[3].content,
              case .quote(let quote) = blocks[4].content,
              quote.placements.count == 2,
              case .paragraph(let nested) = quote.placements[0].block.content,
              case .code(let python) = quote.placements[1].block.content,
              python.info == "python",
              case .code(let swift) = blocks[5].content,
              swift.info == "swift",
              case .list(let tasks) = blocks[6].content,
              tasks.items.map(\.checked) == [true, false],
              case .table(let table) = blocks[7].content,
              table.rows.count == 2,
              table.rows.allSatisfy({ $0.cells.count == 2 }),
              case .code(let diagram) = blocks[8].content,
              diagram.richSource?.kind == .mermaid,
              case .paragraph(let invalid) = blocks[9].content,
              case .code(let unsupported) = blocks[10].content,
              unsupported.info == "nr08d-unknown",
              case .paragraph(let missing) = blocks[11].content,
              case .paragraph(let link) = blocks[12].content
        else { throw IntegrationFailure.wrongHierarchy }
        self.mixed = mixed
        self.cover = cover
        self.nested = nested
        self.swift = blocks[5]
        self.python = quote.placements[1].block
        self.diagram = blocks[8]
        self.invalid = invalid
        self.unsupported = unsupported
        self.missing = missing
        self.link = link
    }
}

@MainActor
private func readyCode(_ block: NativeMarkdownBlock,
                       in presentation: NativeCodeHighlightPresentation) throws -> NativeHighlightedCode {
    guard case .code(let code) = block.content,
          let styled = presentation.highlightedCode(for: code) else {
        throw IntegrationFailure.missingHighlight
    }
    #expect(String(styled.attributedString.characters).utf8.elementsEqual(code.literal.utf8))
    #expect(styled.attributedString.runs.allSatisfy { $0.link == nil })
    return styled
}

@MainActor
private func snapshot<V: View>(_ view: V, width: CGFloat, dark: Bool) throws -> CGImage {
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

private struct InkCounts {
    var green = 0
    var red = 0
    var dark = 0
    var light = 0
}

private func ink(_ image: CGImage) throws -> InkCounts {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else {
        throw IntegrationFailure.wrongHierarchy
    }
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = buffer.bindMemory(to: UInt8.self)
        var result = InkCounts()
        for i in stride(from: 0, to: p.count, by: 4) {
            let r = Int(p[i]), g = Int(p[i+1]), b = Int(p[i+2])
            if g > 100 && g > r + 40 && g > b + 25 { result.green += 1 }
            if r > 90 && r > g + 30 && r > b + 20 { result.red += 1 }
            if r < 100 && g < 100 && b < 100 { result.dark += 1 }
            if r > 200 && g > 200 && b > 200 { result.light += 1 }
        }
        return result
    }
}

@MainActor
private func checkRich(_ document: NativeMarkdownDocument, key: RichDocumentIdentity,
                       harness: IntegratedHarness) throws
    -> (NativeInlineMathPresentation, [PreparedNodeID: NativeRichResolution]) {
    let results = harness.richSession.bindings(for: key, revision: document.revision)
    let occurrences = document.richOccurrences
    #expect(occurrences.map(\.source.kind) == [
        .mathInline, .mathInline, .mathDisplay, .mathInline, .mermaid, .mathInline, .mathInline
    ])
    #expect(Set(occurrences.map(\.id)).count == 7)
    #expect(results.count == 7)
    var ready = 0, failed = 0
    for occurrence in occurrences {
        switch results[occurrence.id] {
        case .ready(let artifact)?:
            ready += 1
            #expect(artifact.request.content == occurrence.source)
            #expect(artifact.request.appearance == key.appearance)
        case .failed(let source, _)?:
            failed += 1
            #expect(source.source == #"\thisCommandDoesNotExistNR08D"#)
        case nil:
            Issue.record("Missing rich occurrence")
        }
    }
    #expect(ready == 6)
    #expect(failed == 1)
    return (try #require(harness.richSession.inlineBindings(for: key, revision: document.revision)), results)
}

@MainActor
private func checkComposition(_ blocks: FixtureBlocks, math: NativeInlineMathPresentation,
                              images: NativeDocumentImagePresentation,
                              code: NativeCodeHighlightPresentation) throws {
    #expect(math.resolvedText(for: blocks.mixed).attachmentCount == 2)
    #expect(images.inlineSequenceCount == 1)
    #expect(images.standaloneCount == 1)
    let joined = try #require(images.inlineText(for: blocks.mixed))
    #expect(joined.attachmentCount == 3)
    #expect(joined.accessibleText == #"A badge and $\frac{1}{2}$, again $\frac{1}{2}$."#)
    #expect(String(joined.attributedString.characters).utf8.elementsEqual(String(blocks.mixed.attributedString.characters).utf8))
    #expect(math.resolvedText(for: blocks.nested).attachmentCount == 1)
    let final = math.resolvedText(for: blocks.invalid)
    #expect(final.attachmentCount == 1)
    #expect(final.accessibleText.contains(#"$\thisCommandDoesNotExistNR08D$"#))
    #expect(images.standaloneImage(for: blocks.cover)?.label == "Cover")
    #expect(images.standaloneImage(for: blocks.missing) == nil)
    #expect(blocks.missing.accessibleText.contains("[Image: Missing resource]"))
    #expect(code.count == 2)
    _ = try readyCode(blocks.swift, in: code)
    _ = try readyCode(blocks.python, in: code)
    #expect(code.highlightedCode(for: blocks.unsupported) == nil)
    #expect(blocks.link.attributedString.runs.allSatisfy { $0.link == nil })
}

@Test @MainActor func actualIntegratedDocumentPreservesProviderCompositionAcrossAppearanceAndStyle() async throws {
    _ = NSApplication.shared
    let source = IntegratedReadingFixture.markdown
    let artwork = try IntegratedReadingFixture.artwork()
    let catalog = try IntegratedReadingFixture.resources(source: source, artwork: artwork)
    let harness = IntegratedHarness()
    let light = harness.request(source)
    await harness.richSession.load(light, provider: harness.rich)
    let document = try harness.document(light)
    #expect(document.source.utf8.elementsEqual(source.utf8))
    let blocks = try FixtureBlocks(document)
    let (math, rich) = try checkRich(document, key: light, harness: harness)
    // Explicitly exercise both partial and complete image publication for
    // this same document; image-only must not be reused for current math.
    let (imageOnlyKey, imageOnly) = try harness.images(document, resources: catalog, math: nil)
    #expect(imageOnly.inlineText(for: blocks.mixed)?.attachmentCount == 1)
    let (imageKey, images) = try harness.images(document, resources: catalog, math: math)
    #expect(harness.imageSession.presentation(for: imageOnlyKey) == nil)
    let (codeKey, code) = try await harness.highlight(document, theme: .light)
    try checkComposition(blocks, math: math, images: images, code: code)
    #expect(harness.rich.statistics().producerCalls == 6)
    #expect(harness.rich.statistics().hits == 1)
    #expect(harness.codeSession.analysisAttempts == 1)
    let view = MarkdownView(document: document)
        .nativeRichArtifacts(rich)
        .nativeRichInlineMath(math)
        .nativePreparedImages(images)
        .nativeCodeHighlights(code)
    let wide = try snapshot(view, width: 640, dark: false)
    let narrow = try snapshot(view, width: 240, dark: false)
    let wideInk = try ink(wide)
    let narrowInk = try ink(narrow)
    #expect(wideInk.green > 1000 && wideInk.red > 5)
    #expect(narrowInk.green > 1000 && narrowInk.red > 5)
    #expect(narrow.height > wide.height)
    let codeOnly = try snapshot(MarkdownBlockView(block: blocks.swift).nativeCodeHighlights(code),
                                width: 520, dark: false)
    #expect(try ink(codeOnly).red > 5)

    let dark = harness.request(source, appearance: .dark)
    #expect(harness.richSession.inlineBindings(for: dark, revision: document.revision) == nil)
    await harness.richSession.load(dark, provider: harness.rich)
    let darkDoc = try harness.document(dark)
    #expect(darkDoc.revision == document.revision)
    #expect(darkDoc.highlightIdentity == document.highlightIdentity)
    #expect(harness.richSession.bindings(for: light, revision: document.revision).isEmpty)
    let (darkMath, darkRich) = try checkRich(darkDoc, key: dark, harness: harness)
    let (_, darkImages) = try harness.images(darkDoc, resources: catalog, math: darkMath)
    #expect(harness.imageSession.presentation(for: imageKey) == nil)
    let (darkCodeKey, darkCode) = try await harness.highlight(darkDoc, theme: .dark)
    #expect(harness.codeSession.value(for: codeKey) == nil)
    let darkBlocks = try FixtureBlocks(darkDoc)
    try checkComposition(darkBlocks, math: darkMath, images: darkImages, code: darkCode)
    let darkImage = try snapshot(MarkdownView(document: darkDoc)
        .nativeRichArtifacts(darkRich).nativeRichInlineMath(darkMath)
        .nativePreparedImages(darkImages).nativeCodeHighlights(darkCode), width: 640, dark: true)
    let darkInk = try ink(darkImage)
    #expect(darkInk.green > 1000 && darkInk.red > 5)
    #expect(harness.rich.statistics().producerCalls == 12)
    #expect(harness.rich.statistics().hits == 2)
    #expect(harness.richSession.native.statistics().nativeBuilds == 1)

    let styled = harness.request(source, style: .system, appearance: .dark)
    await harness.richSession.load(styled, provider: harness.rich)
    let styledDoc = try harness.document(styled)
    #expect(styledDoc.revision == document.revision)
    #expect(styledDoc.highlightIdentity != document.highlightIdentity)
    let styledBlocks = try FixtureBlocks(styledDoc)
    #expect(darkImages.inlineText(for: styledBlocks.mixed) == nil)
    if case .code(let swift) = styledBlocks.swift.content {
        #expect(darkCode.highlightedCode(for: swift) == nil)
    }
    let (styledMath, styledRich) = try checkRich(styledDoc, key: styled, harness: harness)
    let (styledImagesKey, styledImages) = try harness.images(styledDoc, resources: catalog, math: styledMath)
    let (_, styledCode) = try await harness.highlight(styledDoc, theme: .dark)
    #expect(harness.codeSession.value(for: darkCodeKey) == nil)
    try checkComposition(styledBlocks, math: styledMath, images: styledImages, code: styledCode)
    #expect(harness.rich.statistics().producerCalls == 13)
    #expect(harness.rich.statistics().hits == 8)
    #expect(harness.codeSession.analysisAttempts == 1)
    #expect(harness.codeSession.projectionBuilds == 3)
    #expect(harness.richSession.native.statistics().nativeBuilds == 2)

    // Revocation leaves math/highlight valid but removes all image artwork.
    let empty = try #require(NativeImageResources(source: source, images: [:]))
    let (_, revoked) = try harness.images(styledDoc, resources: empty, math: styledMath)
    #expect(harness.imageSession.presentation(for: styledImagesKey) == nil)
    #expect(revoked.inlineSequenceCount == 0 && revoked.standaloneCount == 0)
    #expect(styledMath.resolvedText(for: styledBlocks.mixed).attachmentCount == 2)
    let revokedImage = try snapshot(MarkdownView(document: styledDoc)
        .nativeRichArtifacts(styledRich).nativeRichInlineMath(styledMath)
        .nativePreparedImages(revoked).nativeCodeHighlights(styledCode), width: 640, dark: true)
    #expect(try ink(revokedImage).green < darkInk.green - 1000)
    #expect(try ink(revokedImage).red > 5)
    #expect(harness.rich.statistics().producerCalls == 13)
    #expect(harness.codeSession.analysisAttempts == 1)

    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_INTEGRATED_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr08d-light-wide", wide), ("nr08d-light-narrow", narrow),
                              ("nr08d-dark-wide", darkImage), ("nr08d-revoked", revokedImage),
                              ("nr08d-code", codeOnly)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let receipt = "richOccurrences=7\nrichReady=6\nrichRefused=1\ninlineAttachments=3\n" +
            "standaloneImages=1\nhighlightedBlocks=2\nnativeBuilds=\(harness.richSession.native.statistics().nativeBuilds)\n" +
            "analysisAttempts=\(harness.codeSession.analysisAttempts)\nprojectionBuilds=\(harness.codeSession.projectionBuilds)\n" +
            "producerCalls=\(harness.rich.statistics().producerCalls)\ncacheHits=\(harness.rich.statistics().hits)\n" +
            "wide=\(wide.width)x\(wide.height)\nnarrow=\(narrow.width)x\(narrow.height)\n" +
            "wideGreen=\(wideInk.green)\nwideRed=\(wideInk.red)\ndarkGreen=\(darkInk.green)\ndarkRed=\(darkInk.red)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr08d-integrated-receipt.txt"))
        try Data(source.utf8).write(to: dir.appendingPathComponent("nr08d-fixture.md"))
    }
}

@Test @MainActor func actualIntegratedSourceEditRequiresNewImageAuthorityAndCodeAnalysis() async throws {
    _ = NSApplication.shared
    let harness = IntegratedHarness()
    let oldSource = "A ![badge](sample.png) and $x^2$.\n\n```swift\nlet answer = 42\n```"
    let newSource = "A ![badge](sample.png) and $x^3$.\n\n```swift\nlet answer = 43\n```"
    let artwork = try IntegratedReadingFixture.artwork()
    let oldCatalog = try IntegratedReadingFixture.resources(source: oldSource, artwork: artwork)
    let old = harness.request(oldSource)
    await harness.richSession.load(old, provider: harness.rich)
    let first = try harness.document(old)
    let firstMath = try #require(harness.richSession.inlineBindings(for: old, revision: first.revision))
    let (firstImageKey, firstImages) = try harness.images(first, resources: oldCatalog, math: firstMath)
    let (firstCodeKey, firstCode) = try await harness.highlight(first, theme: .light)
    guard case .paragraph(let firstText) = try #require(first.blocks.first).content,
          case .code(let firstBlock) = try #require(first.blocks.last).content else {
        throw IntegrationFailure.wrongHierarchy
    }
    #expect(firstImages.inlineText(for: firstText)?.attachmentCount == 2)
    #expect(firstCode.highlightedCode(for: firstBlock) != nil)
    let firstOccurrence = try #require(first.richOccurrences.first)

    let new = harness.request(newSource)
    await harness.richSession.load(new, provider: harness.rich)
    let second = try harness.document(new)
    #expect(second.revision != first.revision)
    #expect(harness.richSession.bindings(for: old, revision: first.revision).isEmpty)
    let secondMath = try #require(harness.richSession.inlineBindings(for: new, revision: second.revision))
    let secondOccurrence = try #require(second.richOccurrences.first)
    #expect(secondOccurrence.id != firstOccurrence.id)
    #expect(secondOccurrence.source.source == "x^3")
    guard case .paragraph(let secondText) = try #require(second.blocks.first).content,
          case .code(let secondBlock) = try #require(second.blocks.last).content else {
        throw IntegrationFailure.wrongHierarchy
    }
    #expect(firstImages.inlineText(for: secondText) == nil)
    #expect(firstCode.highlightedCode(for: secondBlock) == nil)
    let (_, refused) = try harness.images(second, resources: oldCatalog, math: secondMath)
    #expect(harness.imageSession.presentation(for: firstImageKey) == nil)
    #expect(refused.inlineSequenceCount == 0 && refused.standaloneCount == 0)
    #expect(secondMath.resolvedText(for: secondText).attachmentCount == 1)
    let secondCatalog = try IntegratedReadingFixture.resources(source: newSource, artwork: artwork)
    let (_, admitted) = try harness.images(second, resources: secondCatalog, math: secondMath)
    #expect(admitted.inlineText(for: secondText)?.attachmentCount == 2)
    let (_, newCode) = try await harness.highlight(second, theme: .light)
    #expect(harness.codeSession.value(for: firstCodeKey) == nil)
    let newValue = try #require(newCode.highlightedCode(for: secondBlock))
    #expect(String(newValue.attributedString.characters) == "let answer = 43\n")
    #expect(newCode.highlightedCode(for: firstBlock) == nil)
    #expect(harness.codeSession.analysisAttempts == 2)
    #expect(harness.codeSession.projectionBuilds == 2)
    #expect(harness.richSession.native.statistics().nativeBuilds == 2)
    #expect(harness.rich.statistics().producerCalls == 2)
}
#endif
