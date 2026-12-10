// SPDX-License-Identifier: Apache-2.0
import SwiftUIMDCore
import Testing

@Test func richFenceAdmissionUsesTypedASTNotSourceScanning() throws {
    let markdown = """
    A dollar formula $x$ and `math` are ordinary inline text.

    ```math
    x^2
    ```

    ```mermaid
    graph LR
      A --> B
    ```

    ```math extra
    y
    ```

        indented math

    ```swift
    let a = 1
    ```
    """
    let doc = try MarkdownPreparer().prepare(markdown)
    let codes = doc.blocks.compactMap { block -> PreparedCode? in
        if case .code(let code) = block.content { return code }
        return nil
    }
    #expect(codes.count == 5)
    let admitted = codes.compactMap { RichArtifactSource(code: $0, admission: .standard) }
    #expect(admitted.map(\.kind) == [.mathDisplay, .mermaid])
    #expect(admitted.first?.source == "x^2\n")
}

@Test func richArtifactKeysAreByteExactAndContextSensitive() throws {
    let a = RichArtifactSource(kind: .mathInline, source: "é")
    let b = RichArtifactSource(kind: .mathInline, source: "e\u{0301}")
    #expect(a.source == b.source)
    #expect(a != b)
    let base = try #require(RichArtifactRequest(content: a))
    #expect(base != RichArtifactRequest(content: b))
    #expect(base != RichArtifactRequest(content: a, appearance: .dark))
    #expect(base != RichArtifactRequest(content: a, mathPointSize: 20))
    #expect(base != RichArtifactRequest(content: .init(kind: .mathDisplay, source: a.source)))
    #expect(Set([a, b]).count == 2)
}

@Test func richRequestsAreBoundedAndRejectInvalidSize() {
    let a = RichArtifactSource(kind: .mathInline, source: "x")
    #expect(RichArtifactRequest(content: a, mathPointSize: .nan) == nil)
    #expect(RichArtifactRequest(content: a, mathPointSize: 0) == nil)
    #expect(RichArtifactRequest(content: .init(kind: .mathDisplay, source: "")) == nil)
    #expect(RichArtifactRequest(content: .init(kind: .mathDisplay, source: String(repeating: "x", count: 16385))) == nil)
    #expect(RichArtifactRequest(content: .init(kind: .mermaid, source: String(repeating: "x", count: 32769))) == nil)
}
