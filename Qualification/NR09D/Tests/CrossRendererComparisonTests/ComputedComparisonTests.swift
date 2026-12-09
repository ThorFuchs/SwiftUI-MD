// SPDX-License-Identifier: Apache-2.0
// NR09D.2: computed cross-renderer comparison. The pinned donor stylesheet
// and SwiftGFM's HTML are laid out by an offscreen WKWebView; WebKit's
// computed styles (user-agent defaults included) are compared per role with
// the native renderer's semantic values, and the document heights and a
// side-by-side rendering are recorded. Qualification only: WebKit never
// enters the root package or the visible native renderer.
#if os(macOS)
import AppKit
import CanonicalThemeWitness
import Foundation
import SwiftGFM
import SwiftUI
@testable import SwiftUIMD
@testable import SwiftUIMDCore
import Testing
import WebKit

private typealias Contract = SemanticStyleContract

private let comparisonSource = """
# Heading one

Paragraph text with **strong**, *emphasis*, a [link](https://example.com/guide), ~~strike~~ and `inline code`.

## Heading two

### Heading three

> A quoted paragraph.

- First item
- Second item

1. Ordered one
2. Ordered two

- [x] Done task
- [ ] Open task

| Name | Value |
| - | - |
| Tea | 3 |

```
let code = 1
```

---

Closing paragraph.
"""

private let pageWidth = 720.0

// MARK: Donor model from the embedded canonical default

private func donorTheme(_ core: Contract.ResolvedDocumentTheme) throws -> ResolvedDocumentTheme {
    func color(_ value: Contract.ResolvedThemeColor) throws -> ResolvedThemeColor {
        try #require(ResolvedThemeColor(hex: value.hex))
    }
    func length(_ value: Contract.ResolvedLength?) throws -> ResolvedLength? {
        guard let value else { return nil }
        return try #require(ResolvedLength(value: value.value, unit: value.unit == .px ? .px : .rem))
    }
    func surface(_ value: Contract.ResolvedThemeSurface?) throws -> ResolvedThemeSurface? {
        switch value {
        case .solid(let fill)?: return .solid(try color(fill))
        case .linearTwoStop(let a, let b, let degrees)?:
            return .linearTwoStop(try color(a), try color(b), degrees: degrees)
        case nil: return nil
        }
    }
    func mode(_ m: Contract.ResolvedThemeMode) throws -> ResolvedThemeMode {
        let styles: [ResolvedSemanticStyle] = try m.styles.map { s in
            let role = try #require(DocumentStyleRole(rawValue: s.role.rawValue))
            let l = s.layout
            return .init(role: role,
                font: try s.font.map { try #require(ResolvedThemeFont(rawValue: $0.rawValue)) },
                foreground: try s.foreground.map(color), size: try length(s.size),
                surface: try surface(s.surface),
                text: .init(weight: try s.text.weight.map { try #require(StyleFontWeight(rawValue: $0.rawValue)) },
                            slant: try s.text.slant.map { try #require(StyleFontSlant(rawValue: $0.rawValue)) },
                            decoration: try s.text.decoration.map {
                                try #require(StyleTextDecoration(rawValue: $0.rawValue)) }),
                layout: .init(leading: try l.leading.map { try #require(ResolvedLeading(ratio: $0.ratio)) },
                    alignment: try l.alignment.map { try #require(StyleAlignment(rawValue: $0.rawValue)) },
                    firstLineIndent: try length(l.firstLineIndent), before: try length(l.before),
                    after: try length(l.after), indent: try length(l.indent),
                    itemSpacing: try length(l.itemSpacing),
                    markerPosition: try l.markerPosition.map {
                        try #require(StyleMarkerPosition(rawValue: $0.rawValue)) },
                    measure: try length(l.measure)),
                marker: try s.marker.map { try #require(StyleMarkerKind(rawValue: $0.rawValue)) })
        }
        let measure = try #require(try length(m.layout.measure))
        let spacing = try #require(try length(m.layout.paragraphSpacing))
        return .init(mode: m.mode == .light ? .light : .dark, paper: try color(m.paper),
            ink: try color(m.ink), accent: try color(m.accent), muted: try color(m.muted),
            rule: try color(m.rule), code: try color(m.code),
            layout: .init(leading: try #require(ResolvedLeading(ratio: m.layout.leading.ratio)),
                          measure: measure, paragraphSpacing: spacing),
            styles: styles)
    }
    return .init(identity: .init(id: core.identity.id, revision: core.identity.revision, name: core.identity.name),
        profile: try #require(ThemeRoleProfile(rawValue: core.profile.rawValue)),
        light: try mode(core.light), dark: try mode(core.dark), diagnostics: [])
}

// MARK: WebKit side

@MainActor
private final class PageLoader: NSObject, WKNavigationDelegate {
    var continuation: CheckedContinuation<Void, Error>?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        continuation?.resume(); continuation = nil
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: error); continuation = nil
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        continuation?.resume(throwing: error); continuation = nil
    }
}

/// Probe selectors in the cmark-gfm HTML, keyed by the role path compared.
private let probes: [(path: [Contract.DocumentStyleRole], selector: String)] = [
    ([.paragraph], "main > p"),
    ([.h1], "main > h1"), ([.h2], "main > h2"), ([.h3], "main > h3"),
    ([.quote], "main > blockquote"), ([.quote, .paragraph], "main > blockquote > p"),
    ([.code], "main > pre"),
    ([.paragraph, .strong], "main > p strong"), ([.paragraph, .emphasis], "main > p em"),
    ([.paragraph, .link], "main > p a"), ([.paragraph, .strikethrough], "main > p del"),
    ([.paragraph, .inlineCode], "main > p code"),
    ([.unorderedList], "main > ul"), ([.orderedList], "main > ol"),
    ([.unorderedList, .listItem], "main > ul > li:not(:has(> input))"),
    ([.unorderedList, .taskListItem], "main > ul > li:has(> input)"),
    ([.table], "main > table"),
    ([.table, .tableHeaderRow, .tableHeader], "main th"),
    ([.table, .tableBodyRow, .tableBodyCell], "main td"),
]

private let probeScript = """
const out = {};
for (const [name, selector] of Object.entries(probes)) {
  const element = document.querySelector(selector);
  if (!element) { out[name] = null; continue; }
  const s = getComputedStyle(element);
  out[name] = { fontFamily: s.fontFamily, fontSize: s.fontSize, fontWeight: s.fontWeight,
    fontStyle: s.fontStyle, color: s.color, lineHeight: s.lineHeight, marginTop: s.marginTop,
    marginBottom: s.marginBottom, backgroundColor: s.backgroundColor, backgroundImage: s.backgroundImage };
}
out.__mainHeight = String(document.querySelector("main").getBoundingClientRect().height);
const blocks = [];
for (const element of document.querySelector("main").children) {
  const s = getComputedStyle(element);
  blocks.push([element.tagName.toLowerCase(), String(element.getBoundingClientRect().height),
    s.marginTop, s.marginBottom].join(" "));
}
out.__blocks = blocks.join("|");
return JSON.stringify(out);
"""

@MainActor
private func loadDonor(css: String, html: String) async throws -> (WKWebView, [String: [String: String]], Double) {
    let page = "<!doctype html><html><head><meta charset=\"utf-8\"><style>\(css)</style></head>"
        + "<body><main>\(html)</main></body></html>"
    let configuration = WKWebViewConfiguration()
    // Offline: no network, no scripts beyond the probe evaluated here.
    configuration.defaultWebpagePreferences.allowsContentJavaScript = false
    let view = WKWebView(frame: NSRect(x: 0, y: 0, width: pageWidth, height: 2400), configuration: configuration)
    let loader = PageLoader()
    view.navigationDelegate = loader
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
        loader.continuation = continuation
        view.loadHTMLString(page, baseURL: nil)
    }
    var map: [String: String] = [:]
    for (index, probe) in probes.enumerated() { map["p\(index)"] = probe.selector }
    let raw = try await view.callAsyncJavaScript(probeScript, arguments: ["probes": map],
        in: nil, contentWorld: .defaultClient)
    let text = try #require(raw as? String)
    let object = try JSONSerialization.jsonObject(with: Data(text.utf8))
    let json = try #require(object as? [String: Any])
    var result: [String: [String: String]] = [:]
    for (key, value) in json {
        if let entry = value as? [String: String] { result[key] = entry }
    }
    let heightText = try #require(json["__mainHeight"] as? String)
    let height = try #require(Double(heightText))
    withExtendedLifetime(loader) {}
    donorBlocks = (json["__blocks"] as? String)?.split(separator: "|").map(String.init) ?? []
    return (view, result, height)
}

/// Top-level DOM blocks as "tag height marginTop marginBottom" (diagnostic).
@MainActor private var donorBlocks: [String] = []

// MARK: Value normalization

private func format(_ value: Double) -> String {
    var text = String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), value)
    while text.last == "0" { text.removeLast() }
    if text.last == "." { text.removeLast() }
    return text
}

private func pixels(_ value: String) -> Double? {
    value.hasSuffix("px") ? Double(value.dropLast(2)) : nil
}

private func cssHex(_ value: String) -> String? {
    // rgb(r, g, b) / rgba(r, g, b, a); fully transparent -> "transparent".
    guard let open = value.firstIndex(of: "("), value.hasSuffix(")") else { return nil }
    let parts = value[value.index(after: open)..<value.index(before: value.endIndex)]
        .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
    guard parts.count >= 3, let r = Int(parts[0]), let g = Int(parts[1]), let b = Int(parts[2]) else { return nil }
    if parts.count == 4, Double(parts[3]) == 0 { return "transparent" }
    return String(format: "#%02X%02X%02X", r, g, b)
}

private func familyKey(_ value: String) -> String {
    value.replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "\"", with: "")
        .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        .joined(separator: ",")
}

private func fontCSS(_ font: Contract.ResolvedThemeFont) -> String {
    switch font {
    case .georgia: "Georgia, serif"
    case .helveticaNeue: "Helvetica Neue, sans-serif"
    case .menlo: "Menlo, monospace"
    case .avenirNext: "Avenir Next, sans-serif"
    case .timesNewRoman: "Times New Roman, serif"
    case .arial: "Arial, sans-serif"
    case .systemSans: "-apple-system, BlinkMacSystemFont, sans-serif"
    case .serif: "serif"
    case .sansSerif: "sans-serif"
    case .monospace: "monospace"
    }
}

private struct ComputedRecord {
    let mode: String
    let path: String
    let property: String
    let donor: String
    let native: String
    var equal: Bool { donor == native }
}

/// Native semantic values in the same normalized vocabulary as WebKit's.
private func nativeValues(_ selection: SemanticStyleSelection, path: [Contract.DocumentStyleRole])
    -> [String: String] {
    let full = [Contract.DocumentStyleRole.body] + path
    let role = path.last!
    var result: [String: String] = [:]
    if let type = SemanticTypographyProjection.resolve(selection: selection, rolePath: full) {
        result["font-family"] = familyKey(fontCSS(type.font))
        result["font-size"] = format(type.logicalFontPixels)
        result["font-weight"] = String(type.weight)
        result["font-style"] = type.slant.rawValue
        if let leading = SemanticGeometryProjection.leading(selection: selection, rolePath: full) {
            result["line-height"] = format(leading.ratio)
        }
    }
    result["color"] = SemanticPaintProjection.foreground(selection: selection, rolePath: full)?.color.hex ?? "-"
    if let spacing = SemanticGeometryProjection.blockSpacing(selection: selection, role: role) {
        result["margin-top"] = format(spacing.before)
        result["margin-bottom"] = format(spacing.after)
    } else {
        result["margin-top"] = "(none)"
        result["margin-bottom"] = "(none)"
    }
    switch SemanticPaintProjection.surface(selection: selection, role: role) {
    case .explicit(.solid(let fill)), .paletteDefault(let fill), .documentPaper(let fill):
        result["background"] = fill.hex
    case .explicit(.linearTwoStop):
        result["background"] = "linear-gradient"
    case .transparent, .notApplicable, .outsideProfile, .reserved:
        result["background"] = "transparent"
    }
    return result
}

private func donorValues(_ style: [String: String]) -> [String: String] {
    var result: [String: String] = [:]
    result["font-family"] = familyKey(style["fontFamily"] ?? "")
    let size = pixels(style["fontSize"] ?? "")
    result["font-size"] = size.map(format) ?? "?"
    result["font-weight"] = style["fontWeight"] ?? "?"
    result["font-style"] = style["fontStyle"] ?? "?"
    if let line = pixels(style["lineHeight"] ?? ""), let size, size > 0 {
        result["line-height"] = format((line / size * 100).rounded() / 100)
    } else {
        result["line-height"] = style["lineHeight"] ?? "?"
    }
    result["color"] = cssHex(style["color"] ?? "") ?? "?"
    let top = pixels(style["marginTop"] ?? "") ?? -1, bottom = pixels(style["marginBottom"] ?? "") ?? -1
    result["margin-top"] = format(top)
    result["margin-bottom"] = format(bottom)
    let image = style["backgroundImage"] ?? "none"
    if image.hasPrefix("linear-gradient") {
        result["background"] = "linear-gradient"
    } else {
        result["background"] = cssHex(style["backgroundColor"] ?? "") ?? "?"
    }
    return result
}

/// Block margins are compared only where the native projection owns them.
private let blockRoles: Set<Contract.DocumentStyleRole> = [.paragraph, .h1, .h2, .h3, .h4, .h5, .h6,
    .quote, .code, .unorderedList, .orderedList, .table]

/// Every computed difference, explicitly classified (NR09D.2). A new or
/// vanished difference fails the test.
private let expectedComputedDifferences: [String: String] = {
    // WebKit stores lengths in 1/64 px layout units: the requested 9.6 px
    // heading-2 margin computes as 9.594 px. Same request, not a semantic difference.
    let quantized = "WebKit 1/64 px layout-unit quantization of the same 9.6 px request"
    return ["light|heading.2|margin-bottom": quantized, "dark|heading.2|margin-bottom": quantized]
}()

private func key(_ r: ComputedRecord) -> String { "\(r.mode)|\(r.path)|\(r.property)" }

// MARK: Native rendering

@MainActor
private func nativeView(_ preparation: NativeSemanticDocumentPreparation, paper: Contract.ResolvedThemeColor)
    -> some View {
    let rgb = paper.rgb
    let color = Color(.sRGB, red: Double((rgb >> 16) & 255) / 255,
        green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    return NativeSemanticSequenceView(preparation: preparation)
        .frame(width: CGFloat(pageWidth), alignment: .topLeading)
        .background(color)
}

@MainActor
private func writeSideBySide(donor: NSImage, native: NSImage, to url: URL) throws {
    let width = Int(donor.size.width + native.size.width + 24)
    let height = Int(max(donor.size.height, native.size.height))
    let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.gray.setFill()
    NSRect(x: 0, y: 0, width: width, height: height).fill()
    donor.draw(in: NSRect(x: 0, y: CGFloat(height) - donor.size.height,
                          width: donor.size.width, height: donor.size.height))
    native.draw(in: NSRect(x: donor.size.width + 24, y: CGFloat(height) - native.size.height,
                           width: native.size.width, height: native.size.height))
    NSGraphicsContext.restoreGraphicsState()
    let png = try #require(rep.representation(using: .png, properties: [:]))
    try png.write(to: url)
}

// MARK: Test

@Test @MainActor func nr09dComputedComparisonMatchesClassifiedDifferences() async throws {
    _ = NSApplication.shared
    let snapshot = try SemanticStyleSnapshot.canonicalDefault()
    let donor = try donorTheme(snapshot.theme)
    let html = try MarkdownEngine(configuration: .gfm).render(comparisonSource)
    let evidence = ProcessInfo.processInfo.environment["SWIFTUIMD_NR09D_EVIDENCE_DIR"].map(URL.init(fileURLWithPath:))
    var records: [ComputedRecord] = []
    var heights: [String] = []
    var blockRows: [String] = []

    for mode in [Contract.ResolvedThemeColorMode.light, .dark] {
        let selection = try SemanticStyleSelection(snapshot: snapshot, mode: mode)
        let css = try ReaderThemeCSSProjector.project(donor, mode: mode == .light ? .light : .dark).stylesheet
        let (webView, styles, donorHeight) = try await loadDonor(css: css, html: html)

        for (index, probe) in probes.enumerated() {
            let computed = try #require(styles["p\(index)"], "No element for \(probe.selector)")
            let donorMap = donorValues(computed)
            let nativeMap = nativeValues(selection, path: probe.path)
            var properties = ["font-family", "font-size", "font-weight", "font-style", "color", "line-height"]
            if blockRoles.contains(probe.path.last!) { properties += ["margin-top", "margin-bottom", "background"] }
            for property in properties {
                records.append(.init(mode: mode.rawValue,
                    path: probe.path.map(\.rawValue).joined(separator: " > "), property: property,
                    donor: donorMap[property] ?? "?", native: nativeMap[property] ?? "(not projected)"))
            }
        }

        // Whole-document height at the same width: recorded evidence with a
        // disclosed bound, not a layout parity claim.
        let display = PreparedDisplayDocument(try MarkdownPreparer().prepare(comparisonSource))
        let plan = try #require(SemanticCompoundCompositionPlan.prepare(display, selection: selection))
        let preparation = try #require(try NativeSemanticSequenceRenderer.prepare(plan, availableWidth: pageWidth))
        let host = NSHostingView(rootView: nativeView(preparation, paper: selection.resolvedMode.paper))
        let nativeHeight = Double(host.fittingSize.height)
        let ratio = nativeHeight / donorHeight
        // Diagnostic per-block heights: each top-level source block is
        // prepared and measured alone natively (its own spacing included),
        // next to the WebKit element box and its computed margins.
        if mode == .light {
            let chunks = comparisonSource.components(separatedBy: "\n\n")
            for (index, chunk) in chunks.enumerated() {
                let single = PreparedDisplayDocument(try MarkdownPreparer().prepare(chunk))
                guard let singlePlan = SemanticCompoundCompositionPlan.prepare(single, selection: selection),
                      let singlePrep = try NativeSemanticSequenceRenderer.prepare(singlePlan, availableWidth: pageWidth)
                else { continue }
                let measured = NSHostingView(rootView: nativeView(singlePrep, paper: selection.resolvedMode.paper))
                let dom = index < donorBlocks.count ? donorBlocks[index] : "?"
                blockRows.append("| \(index + 1) | `\(dom)` | \(format(Double(measured.fittingSize.height))) |")
            }
        }
        heights.append("\(mode.rawValue): donor \(format(donorHeight)) pt, native \(format(nativeHeight)) pt, ratio \(format(ratio))")
        // NR09E: the native block layout follows the donor box model, so
        // the whole-document height agrees within 2 % (font metric rounding).
        #expect(ratio > 0.98 && ratio < 1.02, "Document height outside the NR09E bound: \(heights.last!)")

        if let evidence {
            try FileManager.default.createDirectory(at: evidence, withIntermediateDirectories: true)
            webView.frame.size.height = CGFloat(donorHeight.rounded(.up))
            let shot = try await webView.takeSnapshot(configuration: nil)
            let renderer = ImageRenderer(content: nativeView(preparation, paper: selection.resolvedMode.paper))
            renderer.scale = 1
            let native = try #require(renderer.nsImage)
            try writeSideBySide(donor: shot, native: native,
                to: evidence.appendingPathComponent("nr09d-side-by-side-\(mode.rawValue).png"))
        }
    }

    let differences = records.filter { !$0.equal }
    var found: [String: String] = [:]
    for r in differences { found[key(r)] = "webkit \(r.donor) / native \(r.native)" }
    let unexpected = found.keys.filter { expectedComputedDifferences[$0] == nil }.sorted()
    let vanished = expectedComputedDifferences.keys.filter { found[$0] == nil }.sorted()
    print("NR09D-HEIGHTS " + heights.joined(separator: "; "))
    for row in blockRows { print("NR09D-BLOCK " + row) }
    print("NR09D-COMPARISONS \(records.count) equal \(records.count - differences.count)")
    for k in unexpected { print("NR09D-UNCLASSIFIED \(k) :: \(found[k]!)") }
    #expect(unexpected.isEmpty, "Unclassified computed differences: \(unexpected.count)")
    #expect(vanished.isEmpty, "Vanished: \(vanished)")

    if let evidence {
        var lines = ["| Mode | Path | Property | WebKit computed | Native | Result |", "| --- | --- | --- | --- | --- | --- |"]
        for r in records {
            let result = r.equal ? "equal" : (expectedComputedDifferences[key(r)] ?? "UNCLASSIFIED")
            lines.append("| \(r.mode) | \(r.path) | \(r.property) | `\(r.donor)` | `\(r.native)` | \(result) |")
        }
        lines.append("")
        lines.append("Heights: " + heights.joined(separator: "; "))
        lines += ["", "| Block | WebKit tag, box height, margin-top, margin-bottom | Native height alone (spacing included) |",
                  "| --- | --- | --- |"] + blockRows
        try (lines.joined(separator: "\n") + "\n").write(
            to: evidence.appendingPathComponent("nr09d-computed-matrix.md"), atomically: true, encoding: .utf8)
    }
}
#endif
