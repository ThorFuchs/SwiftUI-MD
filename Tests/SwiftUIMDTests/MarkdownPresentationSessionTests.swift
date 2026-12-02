// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI
@testable import SwiftUIMD
import SwiftUIMDCore
import Testing
#if os(macOS)
import AppKit
import CoreGraphics
#endif

@MainActor
private func ready(_ session: MarkdownPresentationSession,
                   _ request: NativeMarkdownRequest) throws -> NativeMarkdownDocument {
    guard case .ready(let result) = session.phase(for: request) else {
        Issue.record("Expected current ready presentation")
        throw SessionFixtureError.notReady
    }
    return result
}

private enum SessionFixtureError: Error { case notReady }

@Test @MainActor func unchangedAndStyleOnlyRequestsReuseTheRightLayers() async throws {
    let cache = MarkdownPreparationCache()
    let session = MarkdownPresentationSession(cache: cache)
    let source = MarkdownSourceRequest("# Title\n\nA **native** paragraph.")
    let a = NativeMarkdownRequest(source: source, style: .editorial)
    let b = NativeMarkdownRequest(source: source, style: .system)
    #expect(a != b)
    #expect(a == NativeMarkdownRequest(source: source, style: .editorial))
    await session.load(a)
    let first = try ready(session, a)
    await session.load(a)
    await session.load(b)
    let second = try ready(session, b)
    #expect(first.revision == second.revision)
    #expect(first.blocks.map(\.id) == second.blocks.map(\.id))
    await session.load(a)
    let again = try ready(session, a)
    #expect(again.revision == first.revision)
    let core = await cache.statistics()
    let native = session.statistics()
    #expect(core.parseAttempts == 1)
    #expect(core.displayProjections == 1)
    #expect(core.hits == 2)
    #expect(native.nativeBuilds == 2)
    #expect(native.nativeHits == 1)
    #expect(native.unchangedRequests == 1)
    #expect(native.cachedNativeVariants == 2)
}

@Test @MainActor func everyExplicitStyleFieldParticipatesInRequestIdentity() async throws {
    let cache = MarkdownPreparationCache()
    let session = MarkdownPresentationSession(cache: cache)
    let source = MarkdownSourceRequest("# Title\n\n| A | B |\n| - | - |\n| x | y |")
    let initial = NativeMarkdownRequest(source: source)
    await session.load(initial)
    var altered = initial.style
    altered.compounds.tableBorder = .red
    let changed = NativeMarkdownRequest(source: source, style: altered)
    #expect(initial != changed)
    await session.load(changed)
    let doc = try ready(session, changed)
    guard case .table(let table) = try #require(doc.blocks.last).content else {
        Issue.record("Missing table"); return
    }
    #expect(table.border == .red)
    altered.spacingPolicy = .additive
    let third = NativeMarkdownRequest(source: source, style: altered)
    await session.load(third)
    #expect(session.statistics().cachedNativeVariants == 2)
    await session.load(initial)
    #expect(session.statistics().nativeBuilds == 4)
    let s = await cache.statistics()
    #expect(s.parseAttempts == 1)
    #expect(s.displayProjections == 1)
}

@Test @MainActor func changingSourceNeverDisplaysOldPresentationAndInvalidatesNativeVariants() async throws {
    let cache = MarkdownPreparationCache()
    let session = MarkdownPresentationSession(cache: cache)
    let a = NativeMarkdownRequest(source: .init("# A"))
    let b = NativeMarkdownRequest(source: .init("# B"))
    await session.load(a)
    let first = try ready(session, a)
    await session.load(.init(source: a.source, style: .system))
    #expect(session.statistics().cachedNativeVariants == 2)
    guard case .loading = session.phase(for: b) else {
        Issue.record("New input must not display the previous document before task starts"); return
    }
    await session.load(b)
    let second = try ready(session, b)
    #expect(first.revision != second.revision)
    #expect(second.source == "# B")
    #expect(session.statistics().cachedNativeVariants == 1)
    await session.load(a)
    let again = try ready(session, a)
    #expect(again.revision == first.revision)
    #expect(session.statistics().nativeBuilds == 4)
    let stats = await cache.statistics()
    #expect(stats.parseAttempts == 2)
    #expect(stats.displayProjections == 2)
}

private actor DelayGate {
    private var sleeper: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Void, Never>?

    func suspend() async {
        await withCheckedContinuation { continuation in
            sleeper = continuation
            observer?.resume()
            observer = nil
        }
    }

    func waitUntilStarted() async {
        if sleeper != nil { return }
        await withCheckedContinuation { observer = $0 }
    }

    func release() {
        sleeper?.resume()
        sleeper = nil
    }
}

@Test @MainActor func obsoleteCompletionCannotOverwriteNewerPresentation() async throws {
    let cache = MarkdownPreparationCache()
    let gate = DelayGate()
    let session = MarkdownPresentationSession(prepare: { request in
        if request.source == "# Old" { await gate.suspend() }
        return try await cache.prepare(request)
    })
    let old = NativeMarkdownRequest(source: .init("# Old"))
    let new = NativeMarkdownRequest(source: .init("# New"))
    let older = Task { await session.load(old) }
    await gate.waitUntilStarted()
    await session.load(new)
    let fresh = try ready(session, new)
    await gate.release()
    await older.value
    #expect(try ready(session, new).revision == fresh.revision)
    #expect(try ready(session, new).source == "# New")
    #expect(session.statistics().nativeBuilds == 1)
    #expect(session.statistics().staleDiscards == 1)
}

@Test @MainActor func cancelledAndFailedRequestsDoNotPublishStaleContent() async throws {
    let cache = MarkdownPreparationCache()
    let gate = DelayGate()
    let session = MarkdownPresentationSession(prepare: { request in
        if request.source == "cancel" { await gate.suspend() }
        return try await cache.prepare(request)
    })
    let cancelled = NativeMarkdownRequest(source: .init("cancel"))
    let task = Task { await session.load(cancelled) }
    await gate.waitUntilStarted()
    task.cancel()
    await gate.release()
    await task.value
    guard case .idle = session.phase(for: cancelled) else {
        Issue.record("Cancellation must not publish ready or error"); return
    }
    #expect(session.statistics().nativeBuilds == 0)
    let good = NativeMarkdownRequest(source: .init("good"))
    await session.load(good)
    #expect(try ready(session, good).source == "good")
    let bad = NativeMarkdownRequest(source: .init(String(repeating: "x", count: MarkdownPreparer.maximumInputBytes + 1)))
    await session.load(bad)
    guard case .failed(let message) = session.phase(for: bad) else {
        Issue.record("Expected explicit failure"); return
    }
    #expect(message.contains("inputLimit"))
    guard case .loading = session.phase(for: good) else {
        Issue.record("An older request must not leak its presentation"); return
    }
    #expect(session.statistics().nativeBuilds == 1)
}

@Test @MainActor func largeDocumentNativePresentationLifecycleEvidence() async throws {
    let cache = MarkdownPreparationCache()
    let session = MarkdownPresentationSession(cache: cache)
    let source = (0..<1000).map { i in
        "## Section \(i)\n\nA **prepared** paragraph with `code` and a [link][ref].\n\n"
    }.joined() + "[ref]: /manual\n"
    let request = NativeMarkdownRequest(source: .init(source))
    let clock = ContinuousClock()
    let start = clock.now
    await session.load(request)
    let cold = start.duration(to: clock.now)
    let first = try ready(session, request)
    #expect(first.blocks.count == 2000)
    let warmStart = clock.now
    for _ in 0..<32 { await session.load(request) }
    let warm = warmStart.duration(to: clock.now)
    let system = NativeMarkdownRequest(source: request.source, style: .system)
    let styleStart = clock.now
    await session.load(system)
    let restyle = styleStart.duration(to: clock.now)
    #expect(try ready(session, system).revision == first.revision)
    await session.load(request)
    let stats = session.statistics()
    let core = await cache.statistics()
    #expect(stats.nativeBuilds == 2)
    #expect(stats.nativeHits == 1)
    #expect(stats.unchangedRequests == 32)
    #expect(core.parseAttempts == 1)
    #expect(core.displayProjections == 1)
    let receipt = "NR05_NATIVE_PERF bytes=\(request.source.utf8Count) blocks=\(first.blocks.count) cold=\(cold) warm32=\(warm) restyle=\(restyle) nativeBuilds=\(stats.nativeBuilds) nativeHits=\(stats.nativeHits) parses=\(core.parseAttempts) projections=\(core.displayProjections)\n"
    print(receipt)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(receipt.utf8).write(to: url.appendingPathComponent("nr05-native-performance.txt"), options: .atomic)
    }
}

#if os(macOS)
@Test @MainActor func actualCachedPresentationRendersAtTwoWidthsWithoutPreparation() async throws {
    _ = NSApplication.shared
    let cache = MarkdownPreparationCache()
    let session = MarkdownPresentationSession(cache: cache)
    let source = """
    # Prepare once

    **Native** Markdown uses a cached semantic projection. Window width changes reflow this already prepared text.

    - A first item
    - [x] Cached preparation
    - [ ] Native attachments

    | Stage | Work |
    | :--- | ---: |
    | Parse | 1 |
    | Projection | 1 |
    """
    let request = NativeMarkdownRequest(source: .init(source))
    await session.load(request)
    let doc = try ready(session, request)
    func render(width: CGFloat) throws -> CGImage {
        let renderer = ImageRenderer(content:
            MarkdownView(document: doc)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: width, alignment: .leading)
                .padding(12)
                .background(Color.white)
                .environment(\.colorScheme, .light))
        renderer.scale = 1
        renderer.isOpaque = true
        return try #require(renderer.cgImage)
    }
    let wide = try render(width: 600)
    let narrow = try render(width: 270)
    #expect(wide.width == 624)
    #expect(narrow.width == 294)
    #expect(narrow.height > wide.height)
    let s = await cache.statistics()
    #expect(s.parseAttempts == 1)
    #expect(s.displayProjections == 1)
    #expect(session.statistics().nativeBuilds == 1)
    if let path = ProcessInfo.processInfo.environment["SWIFTUIMD_NATIVE_EVIDENCE_DIR"] {
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        for (name, image) in [("wide", wide), ("narrow", narrow)] {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: url.appendingPathComponent("nr05-\(name).png"), options: .atomic)
        }
        let receipt = "wide=\(wide.width)x\(wide.height)\nnarrow=\(narrow.width)x\(narrow.height)\nparses=\(s.parseAttempts)\nprojections=\(s.displayProjections)\nnativeBuilds=\(session.statistics().nativeBuilds)\n"
        try Data(receipt.utf8).write(to: url.appendingPathComponent("nr05-layout.txt"), options: .atomic)
    }
}
#endif
