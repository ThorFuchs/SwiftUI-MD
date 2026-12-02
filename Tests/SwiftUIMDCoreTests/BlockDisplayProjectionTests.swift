// SPDX-License-Identifier: Apache-2.0
import SwiftUIMDCore
import Testing

@Test func standardBlockProjectionPreservesOrderAndIdentity() throws {
    let document = try MarkdownPreparer().prepare("# **Title**\n\nA paragraph.\n\n```swift\nlet x = 1\n```\n\n---\n")
    let blocks = document.blocks.map { BlockDisplayProjection($0, configuration: document.configuration) }
    #expect(blocks.map(\.id) == document.blocks.map(\.id))
    #expect(blocks.map(\.sourceRange) == document.blocks.map(\.sourceRange))
    #expect(blocks.count == 4)
    guard blocks.count == 4,
          case .heading(let level, let title) = blocks[0].content,
          case .paragraph(let paragraph) = blocks[1].content,
          case .code(let code) = blocks[2].content,
          case .thematicBreak = blocks[3].content else {
        Issue.record("Incorrect standard block projection"); return
    }
    #expect(level == 1)
    #expect(title.plainText == "Title")
    #expect(title.runs.first?.traits.contains(.strong) == true)
    #expect(paragraph.plainText == "A paragraph.")
    #expect(code.literal == "let x = 1\n")
    #expect(code.info == "swift")
}

@Test func headingLevelsAndActualBreakProfile() throws {
    let document = try MarkdownPreparer().prepare("# A\n\n## B\n\n### C\n\n#### D\n\n##### E\n\n###### F\n\nline\nbreak")
    let projections = document.blocks.map { BlockDisplayProjection($0, configuration: document.configuration) }
    let levels = projections.compactMap { p -> Int? in
        if case .heading(let level, _) = p.content { return level }
        return nil
    }
    #expect(levels == [1, 2, 3, 4, 5, 6])
    guard case .paragraph(let inline) = try #require(projections.last).content else {
        Issue.record("Missing paragraph"); return
    }
    #expect(inline.plainText == "line break")
}

@Test func compoundBlocksReplaceDeferredPreviewsAndRawHTMLRemainsInert() throws {
    let source = "> quoted **text**\n\n- [x] task\n  - nested\n\n| a | b |\n| - | - |\n| c | d |\n\n<div>raw</div>\n"
    let document = try MarkdownPreparer().prepare(source)
    let projections = document.blocks.map { BlockDisplayProjection($0, configuration: document.configuration) }
    #expect(projections.count == 4)
    guard projections.count == 4,
          case .quote(let quote) = projections[0].content,
          case .list(let list) = projections[1].content,
          case .table(let table) = projections[2].content,
          case .deferred(let raw) = projections[3].content else {
        Issue.record("Expected three native compound projections and an inert fallback"); return
    }
    guard case .paragraph(let text) = try #require(quote.first).content else {
        Issue.record("Missing quote paragraph"); return
    }
    #expect(text.plainText == "quoted text")
    #expect(list.items.first?.checked == true)
    #expect(list.items.first?.blocks.contains { if case .list = $0.content { true } else { false } } == true)
    #expect(table.rows.map { $0.cells.map { $0.content.plainText } } == [["a", "b"], ["c", "d"]])
    #expect(raw.kind == .rawHTML)
    #expect(raw.text.contains("<div>raw</div>"))
    #expect(Array(document.source.utf8) == Array(source.utf8))
}

@Test func richFencesRemainLiteralAndFootnotesRemainDeferred() throws {
    let source = "```math\nx^2\n```\n\nA[^n].\n\n[^n]: note.\n"
    let document = try MarkdownPreparer().prepare(source, configuration: .init(options: [.footnotes]))
    let blocks = document.blocks.map { BlockDisplayProjection($0, configuration: document.configuration) }
    guard case .code(let code) = try #require(blocks.first).content else {
        Issue.record("Math fence must remain literal"); return
    }
    #expect(code.info == "math")
    #expect(code.literal == "x^2\n")
    let note = try #require(blocks.first { if case .deferred(let p) = $0.content { p.kind == .footnote } else { false } })
    guard case .deferred(let p) = note.content else { return }
    #expect(p.text.contains("note."))
}

@Test func siblingSpacingIsExplicitAndBounded() throws {
    let a = try #require(BlockSpacing(before: 31, after: 24))
    let b = try #require(BlockSpacing(before: 16, after: 5))
    let c = try #require(BlockSpacing(before: 10, after: 42))
    #expect(BlockSpacingPolicy.collapsed.gapsBefore([a, b, c]) == [0, 24, 10])
    #expect(BlockSpacingPolicy.additive.gapsBefore([a, b, c]) == [0, 40, 15])
    #expect(BlockSpacingPolicy.collapsed.gapsBefore([]).isEmpty)
    #expect(BlockSpacingPolicy.additive.gapsBefore([a]) == [0])
    #expect(BlockSpacing(before: -1, after: 0) == nil)
    #expect(BlockSpacing(before: .nan, after: 0) == nil)
    #expect(BlockSpacing(before: 0, after: .infinity) == nil)
    #expect(BlockSpacing(before: 4097, after: 0) == nil)
}
