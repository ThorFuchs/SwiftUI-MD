# NR08D integrated qualification consumer

This is a local, Apple-only qualification package, not a distribution product.
It composes the two existing optional adapters with the root native renderer.
See the [exact qualification contract](../../Docs/NR08D-INTEGRATED-RICH-DOCUMENTS.md).

From the repository root on macOS:

```sh
swift test --package-path Qualification/NR08D
swift run --package-path Qualification/NR08D SwiftUIMDIntegratedSpecimen
```

Interactive checklist: observe original source fixture, switch appearance,
document style, eager/lazy, document width and diagram overflow, revoke and
restore image authority, disable/re-enable highlighting, edit source.
Observe math/image composition, literal refusal/fallback, inert links and
code text conservation. Record actual observed results separately; the
automated tests use production sessions and offscreen prepared snapshots,
not scripted GUI gestures. No remote image is requested.
