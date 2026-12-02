// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import CoreGraphics
import Foundation
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDRich
import Testing

@MainActor
private func sessionSnapshot<V: View>(_ view: V, width: CGFloat, dark: Bool) throws -> CGImage {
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

private func hasContrast(_ image: CGImage, dark: Bool) throws -> Bool {
    let w = image.width, h = image.height
    guard w > 0, h > 0, w <= 4096, h <= 4096 else { return false }
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    return try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(data: buffer.baseAddress, width: w, height: h,
            bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let p = buffer.bindMemory(to: UInt8.self)
        return stride(from: 0, to: p.count, by: 4).contains { i in
            dark ? (p[i] > 200 && p[i+1] > 200 && p[i+2] > 200)
                 : (p[i] < 100 && p[i+1] < 100 && p[i+2] < 100)
        }
    }
}

@Test @MainActor func actualLegacyProviderRunsProductionSessionAcrossAppearanceAndRefusal() async throws {
    _ = NSApplication.shared
    let provider = LegacyRichProvider()
    let session = NativeRichDocumentSession()
    let source = #"""
    # Mathematical reading

    Before $\frac{x^2+1}{y-1}$ and again $\frac{x^2+1}{y-1}$ after.

    $$\frac{x^2+1}{y-1}$$

    > Nested $\sqrt{2}$.

    ```mermaid
    graph LR
      A[Start] --> B[Done]
    ```

    Invalid $\thisCommandDoesNotExistNR07D$ but valid $x^2$.
    """#
    let markdown = NativeMarkdownRequest(source: .init(source, mathRecognition: .enabled))
    let light = RichDocumentIdentity(markdown: markdown, appearance: .light,
                                    mathPointSize: 18, provider: ObjectIdentifier(provider))
    let dark = RichDocumentIdentity(markdown: markdown, appearance: .dark,
                                   mathPointSize: 18, provider: ObjectIdentifier(provider))

    await session.load(light, provider: provider)
    guard case .ready(let doc) = session.native.phase(for: markdown) else {
        Issue.record("Expected native document"); return
    }
    let occurrences = doc.richOccurrences
    #expect(doc.source == source)
    #expect(occurrences.map(\.source.kind) == [.mathInline, .mathInline, .mathDisplay, .mathInline, .mermaid, .mathInline, .mathInline])
    guard occurrences.count == 7, doc.blocks.count == 6,
          case .paragraph(let paragraph) = doc.blocks[1].content,
          case .mathDisplay = doc.blocks[2].content,
          case .quote(let quote) = doc.blocks[3].content,
          case .paragraph(let nested) = try #require(quote.placements.first).block.content,
          case .paragraph(let final) = doc.blocks[5].content else {
        Issue.record("Expected complete typed fixture"); return
    }
    #expect(Set(occurrences.map(\.id)).count == 7)

    func check(_ key: RichDocumentIdentity, document: NativeMarkdownDocument) throws -> (NativeInlineMathPresentation, [PreparedNodeID: NativeRichResolution], NativeRichPDF) {
        let results = session.bindings(for: key, revision: document.revision)
        #expect(results.count == 7)
        var ready = 0
        var failed = 0
        for occurrence in occurrences {
            switch results[occurrence.id] {
            case .ready(let art)?:
                ready += 1
                #expect(art.request.content == occurrence.source)
                #expect(art.request.appearance == key.appearance)
                #expect(art.request.mathPointSize == key.mathPointSize)
            case .failed(let source, _)?:
                failed += 1
                #expect(source.source == #"\thisCommandDoesNotExistNR07D"#)
            case nil:
                Issue.record("Missing occurrence")
            }
        }
        #expect(ready == 6)
        #expect(failed == 1)
        let inline = try #require(session.inlineBindings(for: key, revision: document.revision))
        #expect(inline.resolvedText(for: paragraph).attachmentCount == 2)
        #expect(inline.resolvedText(for: nested).attachmentCount == 1)
        let finalText = inline.resolvedText(for: final)
        #expect(finalText.attachmentCount == 1)
        #expect(finalText.accessibleText == String(final.attributedString.characters))
        #expect(finalText.accessibleText.contains(#"$\thisCommandDoesNotExistNR07D$"#))
        guard case .ready(let display)? = results[occurrences[2].id] else {
            throw RichArtifactError.invalidArtwork
        }
        return (inline, results, display)
    }
    let (lightInline, lightResults, lightDisplay) = try check(light, document: doc)
    #expect(provider.statistics().producerCalls == 6)
    #expect(provider.statistics().hits == 1)
    let lightImage = try sessionSnapshot(MarkdownView(document: doc)
        .nativeRichArtifacts(lightResults).nativeRichInlineMath(lightInline), width: 520, dark: false)
    let lightFormula = try sessionSnapshot(NativeRichPDFView(artwork: lightDisplay), width: 220, dark: false)
    #expect(try hasContrast(lightImage, dark: false))
    #expect(try hasContrast(lightFormula, dark: false))

    #expect(session.inlineBindings(for: dark, revision: doc.revision) == nil)
    await session.load(dark, provider: provider)
    guard case .ready(let darkDoc) = session.native.phase(for: markdown) else {
        Issue.record("Expected ready document after appearance change"); return
    }
    #expect(darkDoc.revision == doc.revision)
    #expect(session.bindings(for: light, revision: doc.revision).isEmpty)
    #expect(session.inlineBindings(for: light, revision: doc.revision) == nil)
    let (darkInline, darkResults, darkDisplay) = try check(dark, document: darkDoc)
    #expect(provider.statistics().producerCalls == 12)
    #expect(provider.statistics().hits == 2)
    let darkImage = try sessionSnapshot(MarkdownView(document: darkDoc)
        .nativeRichArtifacts(darkResults).nativeRichInlineMath(darkInline), width: 520, dark: true)
    let darkFormula = try sessionSnapshot(NativeRichPDFView(artwork: darkDisplay), width: 220, dark: true)
    #expect(try hasContrast(darkImage, dark: true))
    #expect(try hasContrast(darkFormula, dark: true))

    await session.load(light, provider: provider)
    guard case .ready(let again) = session.native.phase(for: markdown) else {
        Issue.record("Expected ready document after returning to light"); return
    }
    let (againInline, againResults, _) = try check(light, document: again)
    #expect(again.revision == doc.revision)
    #expect(session.native.statistics().nativeBuilds == 1)
    // Six success occurrences hit the adapter cache; one invalid formula is
    // not retained and must make a new producer attempt.
    #expect(provider.statistics().producerCalls == 13)
    #expect(provider.statistics().hits == 8)
    #expect(provider.statistics().retainedEntries == 10)
    let narrow = try sessionSnapshot(MarkdownView(document: again)
        .nativeRichArtifacts(againResults).nativeRichInlineMath(againInline), width: 180, dark: false)
    #expect(narrow.height > lightImage.height)
    #expect(provider.statistics().producerCalls == 13)

    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_RICH_EVIDENCE_DIR"] {
        let dir = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for (name, image) in [("nr07d-session-light", lightImage), ("nr07d-session-dark", darkImage),
                              ("nr07d-session-narrow", narrow), ("nr07d-formula-light", lightFormula),
                              ("nr07d-formula-dark", darkFormula)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: dir.appendingPathComponent(name + ".png"))
        }
        let stats = provider.statistics()
        let receipt = "occurrences=7\nready=6\nfailed=1\nnativeBuilds=\(session.native.statistics().nativeBuilds)\n" +
            "producerCalls=\(stats.producerCalls)\ncacheHits=\(stats.hits)\nretainedEntries=\(stats.retainedEntries)\n"
        try Data(receipt.utf8).write(to: dir.appendingPathComponent("nr07d-session-receipt.txt"))
    }
}
#endif
