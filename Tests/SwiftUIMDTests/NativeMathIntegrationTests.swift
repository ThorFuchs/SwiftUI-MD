// SPDX-License-Identifier: Apache-2.0
import CoreGraphics
import Foundation
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import Testing

@MainActor
private final class MathWitnessProvider: NativeRichArtifactProvider {
    private let pdf: Data
    private(set) var requests: [RichArtifactRequest] = []
    var refuse = false
    var wrongSource = false
    var delayOld = false
    private var pending: CheckedContinuation<Void, Never>?
    private var started: CheckedContinuation<Void, Never>?

    init() throws {
        let buffer = NSMutableData()
        let consumer = try #require(CGDataConsumer(data: buffer as CFMutableData))
        var box = CGRect(x: 0, y: 0, width: 40, height: 30)
        let ctx = try #require(CGContext(consumer: consumer, mediaBox: &box, nil))
        ctx.beginPDFPage(nil)
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fill(box.insetBy(dx: 3, dy: 3))
        ctx.endPDFPage()
        ctx.closePDF()
        pdf = buffer as Data
    }

    func render(_ request: RichArtifactRequest) async throws -> NativeRichPDF {
        requests.append(request)
        if delayOld && request.content.source == "old" {
            await withCheckedContinuation { continuation in
                pending = continuation
                started?.resume()
                started = nil
            }
        }
        if refuse { throw RichArtifactError.invalidRequest }
        let actual: RichArtifactRequest
        if wrongSource {
            actual = try #require(RichArtifactRequest(content: .init(kind: request.content.kind, source: "wrong"),
                                                        appearance: request.appearance, mathPointSize: request.mathPointSize))
        } else { actual = request }
        return try NativeRichPDF(request: actual, pdf: pdf, width: 40, height: 30,
                                 baseline: actual.content.kind == .mathInline ? 22 : 30)
    }

    func waitForOld() async {
        if pending != nil { return }
        await withCheckedContinuation { started = $0 }
    }

    func releaseOld() {
        pending?.resume()
        pending = nil
    }
}

@MainActor
private func mathKey(_ source: String, provider: MathWitnessProvider,
                     appearance: RichArtifactAppearance = .light,
                     style: NativeMarkdownStyle = .editorial) -> RichDocumentIdentity {
    .init(markdown: .init(source: .init(source, mathRecognition: .enabled), style: style),
          appearance: appearance, mathPointSize: 18, provider: ObjectIdentifier(provider))
}

@MainActor
private func currentMathDocument(_ session: NativeRichDocumentSession,
                                 _ key: RichDocumentIdentity) throws -> NativeMarkdownDocument {
    guard case .ready(let doc) = session.native.phase(for: key.markdown) else {
        throw RichArtifactError.invalidRequest
    }
    return doc
}

@Test @MainActor func typedMathOccurrencesResolveThroughRealDocumentSession() async throws {
    let provider = try MathWitnessProvider()
    let session = NativeRichDocumentSession()
    let source = "Before **$x$**, again $x$.\n\n$$y$$\n\n> Nested $z$.\n\n```mermaid\ngraph LR\nA --> B\n```"
    let key = mathKey(source, provider: provider)
    await session.load(key, provider: provider)
    let doc = try currentMathDocument(session, key)
    #expect(doc.source == source)
    #expect(doc.richOccurrences.map(\.source.kind) == [.mathInline, .mathInline, .mathDisplay, .mathInline, .mermaid])
    #expect(doc.richOccurrences.map(\.source.source) == ["x", "x", "y", "z", "graph LR\nA --> B\n"])
    #expect(Set(doc.richOccurrences.map(\.id)).count == 5)
    #expect(session.bindings(for: key, revision: doc.revision).count == 5)
    guard case .paragraph(let text) = try #require(doc.blocks.first).content else {
        Issue.record("Expected paragraph"); return
    }
    let presentation = try #require(session.inlineBindings(for: key, revision: doc.revision))
    let resolved = presentation.resolvedText(for: text)
    #expect(resolved.attachmentCount == 2)
    #expect(text.attachmentCount == 0)
    #expect(resolved.accessibleText == "Before $x$, again $x$.")
    #expect(String(resolved.attributedString.characters) == String(text.attributedString.characters))
    #expect(resolved.attributedString.runs.allSatisfy { $0.link == nil })
    #expect(session.native.statistics().nativeBuilds == 1)
    guard case .mathDisplay(let math) = doc.blocks[1].content else {
        Issue.record("Expected distinct display math"); return
    }
    #expect(math.formula.fallback == "$$y$$")
}

@Test @MainActor func inlineBindingsRejectStaleRevisionWrongSourceAndStyleVariant() async throws {
    let provider = try MathWitnessProvider()
    let session = NativeRichDocumentSession()
    let key = mathKey("A $x$.", provider: provider)
    await session.load(key, provider: provider)
    let doc = try currentMathDocument(session, key)
    let old = try #require(session.inlineBindings(for: key, revision: doc.revision))
    let occurrence = try #require(doc.richOccurrences.first)
    let wrong = try await provider.render(try #require(RichArtifactRequest(content: .init(kind: .mathInline, source: "wrong"))))
    guard case .paragraph(let text) = try #require(doc.blocks.first).content else { return }
    let invalid = doc.prepareInlineMath(bindings: [occurrence.id: .ready(wrong)])
    #expect(invalid.resolvedText(for: text).attachmentCount == 0)
    let dark = mathKey("A $x$.", provider: provider, appearance: .dark, style: .system)
    #expect(session.inlineBindings(for: dark, revision: doc.revision) == nil)
    await session.load(dark, provider: provider)
    let next = try currentMathDocument(session, dark)
    #expect(next.revision == doc.revision)
    guard case .paragraph(let styled) = try #require(next.blocks.first).content else { return }
    #expect(old.resolvedText(for: styled).attachmentCount == 0)
    let fresh = try #require(session.inlineBindings(for: dark, revision: next.revision))
    #expect(fresh.resolvedText(for: styled).attachmentCount == 1)
    #expect(session.inlineBindings(for: key, revision: doc.revision) == nil)
    #expect(session.inlineBindings(for: dark, revision: UUID()) == nil)
    #expect(session.native.statistics().nativeBuilds == 2)
}

@Test @MainActor func obsoleteMathProviderCompletionCannotPublishIntoNewDocument() async throws {
    let provider = try MathWitnessProvider()
    provider.delayOld = true
    let session = NativeRichDocumentSession()
    let old = mathKey("$old$", provider: provider)
    let new = mathKey("$new$", provider: provider)
    let task = Task { await session.load(old, provider: provider) }
    await provider.waitForOld()
    let first = try currentMathDocument(session, old)
    #expect(session.inlineBindings(for: old, revision: first.revision) == nil)
    await session.load(new, provider: provider)
    let second = try currentMathDocument(session, new)
    provider.releaseOld()
    await task.value
    #expect(first.revision != second.revision)
    #expect(session.bindings(for: old, revision: first.revision).isEmpty)
    #expect(session.inlineBindings(for: old, revision: first.revision) == nil)
    guard case .paragraph(let text) = try #require(second.blocks.first).content else { return }
    let presentation = try #require(session.inlineBindings(for: new, revision: second.revision))
    #expect(presentation.resolvedText(for: text).attachmentCount == 1)
    #expect(presentation.resolvedText(for: text).accessibleText == "$new$")
}

@Test @MainActor func failedOrMismatchedInlineMathKeepsOriginalDelimitedFallback() async throws {
    let provider = try MathWitnessProvider()
    let session = NativeRichDocumentSession()
    let key = mathKey("A $invalid$.", provider: provider)
    provider.refuse = true
    await session.load(key, provider: provider)
    let doc = try currentMathDocument(session, key)
    let id = try #require(doc.richOccurrences.first).id
    guard case .failed(let source, _)? = session.bindings(for: key, revision: doc.revision)[id],
          case .paragraph(let text) = try #require(doc.blocks.first).content else {
        Issue.record("Expected source-preserving failure"); return
    }
    #expect(source.source == "invalid")
    #expect(text.accessibleText == "A $invalid$.")
    #expect(session.inlineBindings(for: key, revision: doc.revision) == nil)
    provider.refuse = false
    provider.wrongSource = true
    await session.load(key, provider: provider)
    #expect(session.inlineBindings(for: key, revision: doc.revision) == nil)
    guard case .failed? = session.bindings(for: key, revision: doc.revision)[id] else {
        Issue.record("Mismatched producer result must fail"); return
    }
}

@Test @MainActor func inlineMathBudgetLeavesUnadmittedOccurrencesAsSource() async throws {
    let provider = try MathWitnessProvider()
    let session = NativeRichDocumentSession()
    let source = Array(repeating: "$x$", count: 34).joined(separator: " ")
    let key = mathKey(source, provider: provider)
    await session.load(key, provider: provider)
    let doc = try currentMathDocument(session, key)
    #expect(provider.requests.count == 32)
    #expect(doc.richOccurrences.count == 34)
    #expect(doc.source == source)
    guard case .paragraph(let text) = try #require(doc.blocks.first).content else { return }
    let p = try #require(session.inlineBindings(for: key, revision: doc.revision))
    let resolved = p.resolvedText(for: text)
    #expect(resolved.attachmentCount == 32)
    #expect(resolved.accessibleText == source)
}
