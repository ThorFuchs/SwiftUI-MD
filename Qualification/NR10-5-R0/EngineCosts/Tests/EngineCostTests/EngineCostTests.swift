// SPDX-License-Identifier: Apache-2.0
#if os(macOS)
import AppKit
import Darwin
import Foundation
import SwiftUIMD
import SwiftUIMDCore
import SwiftUIMDMath
import SwiftUIMDRich
import Testing

// NR10.5 R0: what does starting an engine cost? One line per engine:
//   NR105R0_COST engine=<name> init_ms first_ms warm_ms cached_ms rss_mb webcontent
// init: provider construction; first: first render (engine start);
// warm: a different source on the started engine; cached: the same source
// again. rss_mb: resident size growth of this process from before init to
// after warm. webcontent: WebKit content processes before -> after.

private func residentMB() -> Double {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.resident_size) / 1_048_576 : -1
}

private func webContentProcesses() -> Int {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
    process.arguments = ["-f", "com.apple.WebKit.WebContent"]
    let pipe = Pipe()
    process.standardOutput = pipe
    guard (try? process.run()) != nil else { return -1 }
    process.waitUntilExit()
    let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    return text.split(separator: "\n").count
}

private func ms(_ duration: Duration) -> String {
    let c = duration.components
    return String(format: "%.1f", Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15)
}

private func request(_ kind: SpecialContentKind, _ source: String) throws -> RichArtifactRequest {
    try #require(RichArtifactRequest(content: .init(kind: kind, source: source)))
}

@MainActor
private func measure(_ name: String, _ make: () -> any NativeRichArtifactProvider,
                     first: RichArtifactRequest, warm: RichArtifactRequest) async throws {
    let clock = ContinuousClock()
    let rss0 = residentMB()
    let web0 = webContentProcesses()
    var provider: (any NativeRichArtifactProvider)!
    let initTime = clock.measure { provider = make() }
    let start = clock.now
    let art = try await provider.render(first)
    let firstTime = clock.now - start
    let warmStart = clock.now
    _ = try await provider.render(warm)
    let warmTime = clock.now - warmStart
    let cachedStart = clock.now
    _ = try await provider.render(first)
    let cachedTime = clock.now - cachedStart
    let rss1 = residentMB()
    let web1 = webContentProcesses()
    #expect(art.width > 0 && art.height > 0)
    print("NR105R0_COST engine=\(name) init_ms=\(ms(initTime)) first_ms=\(ms(firstTime))"
        + " warm_ms=\(ms(warmTime)) cached_ms=\(ms(cachedTime))"
        + " rss_mb=\(String(format: "%.1f", rss1 - rss0)) webcontent=\(web0)->\(web1)")
}

// Serialized: each measurement must not overlap another engine's start.
@Suite(.serialized) @MainActor struct EngineCosts {
    init() { _ = NSApplication.shared }

    @Test func swiftMathEngine() async throws {
        try await measure("swift-math-engine", { SwiftMathEngineProvider() },
            first: try request(.mathDisplay, "\\frac{a}{b}+\\sqrt{x^2+1}"),
            warm: try request(.mathInline, "e^{i\\pi}+1=0"))
    }

    @Test func kaTeX() async throws {
        try await measure("katex", { LegacyRichProvider() },
            first: try request(.mathDisplay, "\\frac{a}{b}+\\sqrt{x^2+1}"),
            warm: try request(.mathInline, "e^{i\\pi}+1=0"))
    }

    @Test func mermaid() async throws {
        try await measure("mermaid", { LegacyRichProvider() },
            first: try request(.mermaid, "graph TD; A-->B; B-->C"),
            warm: try request(.mermaid, "sequenceDiagram\n  Alice->>Bob: Hi"))
    }
}
#endif
