// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import Testing

private enum CodeFixtureError: Error { case missingCode }

private func codeDisplay(_ literal: String = "let x = 1") throws -> PreparedDisplayDocument {
    PreparedDisplayDocument(try MarkdownPreparer().prepare("```swift\n" + literal + "\n```"))
}

private func fixtureHighlights(_ display: PreparedDisplayDocument) throws -> PreparedCodeHighlights {
    guard let block = display.blocks.first, case .code(let code) = block.content else {
        throw CodeFixtureError.missingCode
    }
    let runs: [PreparedCodeRun]
    if code.literal.hasPrefix("let ") {
        runs = [.init(text: "let", scopes: ["meta", "keyword.declaration"]),
                .init(text: String(code.literal.dropFirst(3)), scopes: [])]
    } else {
        runs = [.init(text: code.literal, scopes: [])]
    }
    let value = PreparedCodeHighlight(id: block.id, source: code.literal, language: "swift", runs: runs)
    return .init(revision: display.revision, results: [block.id: .ready(value)],
                 attempts: 1, analyzedBytes: code.literal.utf8.count)
}

@MainActor
private func firstCode(_ document: NativeMarkdownDocument) throws -> NativeCodeBlock {
    guard let block = document.blocks.first, case .code(let code) = block.content else {
        throw CodeFixtureError.missingCode
    }
    return code
}

private actor FixtureCodeProvider: CodeHighlightProvider {
    private var calls = 0
    private let delayedRevision: UUID?
    private var sleeper: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Void, Never>?

    init(delayedRevision: UUID? = nil) { self.delayedRevision = delayedRevision }

    func prepare(_ document: PreparedDisplayDocument) async throws -> PreparedCodeHighlights {
        calls += 1
        if document.revision == delayedRevision {
            await withCheckedContinuation { continuation in
                sleeper = continuation
                observer?.resume()
                observer = nil
            }
        }
        return try fixtureHighlights(document)
    }

    func count() -> Int { calls }

    func waitUntilDelayed() async {
        if sleeper != nil { return }
        await withCheckedContinuation { observer = $0 }
    }

    func release() {
        sleeper?.resume()
        sleeper = nil
    }
}

@Test @MainActor func nativeCodeProjectionPreservesLiteralFontAndScopeCascade() throws {
    let display = try codeDisplay()
    let doc = NativeMarkdownRenderer.prepare(display)
    let code = try firstCode(doc)
    let input = try fixtureHighlights(display)
    let theme = NativeCodeTheme(foreground: .black, background: .white, scopes: [
        "meta": .init(color: .blue),
        "keyword": .init(color: .red),
    ])
    #expect(theme.style(for: ["meta", "keyword.declaration"])?.color == .red)
    #expect(theme.style(for: ["meta", "unknown"])?.color == .blue)
    #expect(theme.style(for: ["unknown"]) == nil)
    let prepared = doc.prepareCodeHighlights(input, theme: theme)
    let styled = try #require(prepared.highlightedCode(for: code))
    #expect(prepared.count == 1)
    #expect(String(styled.attributedString.characters).utf8.elementsEqual(code.literal.utf8))
    #expect(styled.attributedString.runs.first?.swiftUI.foregroundColor == .red)
    #expect(styled.attributedString.runs.first?.swiftUI.font == code.font)
    #expect(styled.attributedString.runs.last?.swiftUI.foregroundColor == .black)
    let other = NativeMarkdownRenderer.prepare(display, style: .system)
    #expect(other.revision == doc.revision)
    #expect(prepared.highlightedCode(for: try firstCode(other)) == nil)

    let block = try #require(doc.blocks.first)
    let fake = PreparedCodeHighlight(id: block.id, source: code.literal, language: "swift",
        runs: [.init(text: "not the source", scopes: ["keyword"])])
    let bad = PreparedCodeHighlights(revision: doc.revision,
        results: [block.id: .ready(fake)], attempts: 1, analyzedBytes: code.literal.utf8.count)
    #expect(doc.prepareCodeHighlights(bad, theme: theme).count == 0)
}

@Test @MainActor func codeThemeAndNativeStyleReuseOneCompletedAnalysis() async throws {
    let display = try codeDisplay()
    let first = NativeMarkdownRenderer.prepare(display)
    let second = NativeMarkdownRenderer.prepare(display, style: .system)
    let provider = FixtureCodeProvider()
    let session = NativeCodeHighlightSession()
    let key = CodeAnalysisIdentity(revision: display.revision, provider: ObjectIdentifier(provider))
    await session.analyze(key, document: first, provider: provider)
    let stamp = try #require(session.snapshotID(for: key))
    let light = CodeProjectionIdentity(analysis: key, snapshot: stamp,
        document: first.highlightIdentity, theme: .light)
    session.project(light, document: first)
    let initial = try #require(session.value(for: light))
    #expect(initial.highlightedCode(for: try firstCode(first))?.background == NativeCodeTheme.light.background)
    let dark = CodeProjectionIdentity(analysis: key, snapshot: stamp,
        document: first.highlightIdentity, theme: .dark)
    #expect(session.value(for: dark) == nil)
    session.project(dark, document: first)
    #expect(session.value(for: light) == nil)
    await session.analyze(key, document: second, provider: provider)
    let styled = CodeProjectionIdentity(analysis: key, snapshot: stamp,
        document: second.highlightIdentity, theme: .dark)
    session.project(styled, document: second)
    session.project(styled, document: second)
    let fresh = try #require(session.value(for: styled))
    #expect(fresh.highlightedCode(for: try firstCode(second)) != nil)
    #expect(fresh.highlightedCode(for: try firstCode(first)) == nil)
    #expect(await provider.count() == 1)
    #expect(session.analysisAttempts == 1)
    #expect(session.projectionBuilds == 3)
}

@Test @MainActor func obsoleteCodeAnalysisCannotPublishAcrossDocumentRevision() async throws {
    let oldDisplay = try codeDisplay("let old = 1")
    let newDisplay = try codeDisplay("let new = 2")
    let old = NativeMarkdownRenderer.prepare(oldDisplay)
    let new = NativeMarkdownRenderer.prepare(newDisplay)
    let provider = FixtureCodeProvider(delayedRevision: old.revision)
    let session = NativeCodeHighlightSession()
    let oldKey = CodeAnalysisIdentity(revision: old.revision, provider: ObjectIdentifier(provider))
    let newKey = CodeAnalysisIdentity(revision: new.revision, provider: ObjectIdentifier(provider))
    let task = Task { await session.analyze(oldKey, document: old, provider: provider) }
    await provider.waitUntilDelayed()
    await session.analyze(newKey, document: new, provider: provider)
    let stamp = session.snapshotID(for: newKey)
    await provider.release()
    await task.value
    #expect(stamp != nil)
    #expect(session.snapshotID(for: oldKey) == nil)
    #expect(session.snapshotID(for: newKey) == stamp)
    let key = CodeProjectionIdentity(analysis: newKey, snapshot: stamp,
        document: new.highlightIdentity, theme: .light)
    session.project(key, document: new)
    let presentation = try #require(session.value(for: key))
    let value = try #require(presentation.highlightedCode(for: try firstCode(new)))
    #expect(String(value.attributedString.characters) == "let new = 2\n")
    #expect(presentation.highlightedCode(for: try firstCode(old)) == nil)
}
