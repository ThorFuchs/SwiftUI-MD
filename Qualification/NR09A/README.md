# Canonical style witness

Qualification-only exact donor model and CSS projector from
ViewMarkdown PR #113 at 814c00c56b3421c07452d524c970527357b70158.
See Docs/NR09A-SEMANTIC-STYLE-CONTRACT.md. The authored resolved fixtures
exercise the real donor Encodable wire and CSS projector. They are not
exported personal/saved styles.

```sh
python3 Scripts/generate-nr09a-style-contract.py --check
swift test --package-path Qualification/NR09A
```

## Licence of the donor copies

The donor files in this package are exact copies of source from the ViewMarkdown project by the same copyright holder. They are kept byte-identical so that the qualification can compare them with the donor Git blobs, which is why they carry no SPDX header. They are provided under this repository's Apache License 2.0 (`LICENSE`), for qualification only. They are not part of any SwiftUI-MD product. See `NOTICE`.
