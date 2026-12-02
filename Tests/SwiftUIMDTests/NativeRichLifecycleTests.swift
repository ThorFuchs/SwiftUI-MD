// SPDX-License-Identifier: Apache-2.0
import Foundation
import CoreGraphics
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import Testing

@MainActor
private final class FixtureRichProvider: NativeRichArtifactProvider {
    enum Failure: Error { case rejected }
    private let pdf: Data
    private let reject: Bool
    private(set) var requests: [RichArtifactRequest] = []

    init(reject: Bool = false) throws {
        self.reject = reject
        let buffer = NSMutableData()
        let consumer = try #require(CGDataConsumer(data: buffer as CFMutableData))
        var box = CGRect(x: 0, y: 0, width: 40, height: 30)
        let context = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(box.insetBy(dx: 3, dy: 3))
        context.endPDFPage()
        context.closePDF()
        pdf = buffer as Data
    }

    func render(_ request: RichArtifactRequest) async throws -> NativeRichPDF {
        requests.append(request)
        if reject { throw Failure.rejected }
        return try .init(request: request, pdf: pdf, width: 40, height: 30, baseline: 30)
    }
}

@Test @MainActor func richSessionBindsOnlyCurrentRevisionAndAppearance() async throws {
    let provider = try FixtureRichProvider()
    let session = NativeRichDocumentSession()
    let source = NativeMarkdownRequest(source: .init("```math\nx\n```\n\n```swift\nlet x = 1\n```"))
    let light = RichDocumentIdentity(markdown: source, appearance: .light, mathPointSize: 18, provider: ObjectIdentifier(provider))
    let dark = RichDocumentIdentity(markdown: source, appearance: .dark, mathPointSize: 18, provider: ObjectIdentifier(provider))
    await session.load(light, provider: provider)
    guard case .ready(let doc) = session.native.phase(for: source) else {
        Issue.record("Native document missing"); return
    }
    #expect(session.bindings(for: light, revision: doc.revision).count == 1)
    #expect(session.bindings(for: dark, revision: doc.revision).isEmpty)
    #expect(session.bindings(for: light, revision: UUID()).isEmpty)
    await session.load(dark, provider: provider)
    #expect(session.bindings(for: light, revision: doc.revision).isEmpty)
    #expect(session.bindings(for: dark, revision: doc.revision).count == 1)
    #expect(provider.requests.map(\.appearance) == [.light, .dark])
}

@Test @MainActor func richSessionKeepsExplicitFailureAndOriginalMarkdown() async throws {
    let provider = try FixtureRichProvider(reject: true)
    let session = NativeRichDocumentSession()
    let source = NativeMarkdownRequest(source: .init("```math\ninvalid\n```"))
    let key = RichDocumentIdentity(markdown: source, appearance: .light, mathPointSize: 18, provider: ObjectIdentifier(provider))
    await session.load(key, provider: provider)
    guard case .ready(let doc) = session.native.phase(for: source),
          let block = doc.blocks.first,
          case .failed(let failedSource, _)? = session.bindings(for: key, revision: doc.revision)[block.id] else {
        Issue.record("Failure must remain attached to original native document"); return
    }
    #expect(failedSource.source == "invalid\n")
    #expect(doc.source == source.source.source)
}

@Test @MainActor func richSessionCapsOccurrencesWithoutDroppingSourceBlocks() async throws {
    let provider = try FixtureRichProvider()
    let session = NativeRichDocumentSession()
    let markdown = Array(repeating: "```math\nx\n```", count: 34).joined(separator: "\n\n")
    let source = NativeMarkdownRequest(source: .init(markdown))
    let key = RichDocumentIdentity(markdown: source, appearance: .light, mathPointSize: 18, provider: ObjectIdentifier(provider))
    await session.load(key, provider: provider)
    guard case .ready(let doc) = session.native.phase(for: source) else {
        Issue.record("Native document missing"); return
    }
    #expect(provider.requests.count == 32)
    #expect(doc.blocks.count == 34)
    #expect(session.bindings(for: key, revision: doc.revision).count == 32)
    #expect(doc.source == markdown)
}
