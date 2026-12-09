# Canonical default style witness (NR09B.7)

Qualification-only exact donor sources from ViewMarkdown
814c00c56b3421c07452d524c970527357b70158 (PR #113, TB01F3B.3; the same donor
revision as NR09A). The executable resolves the shipped built-in
`View Markdown Default · Coverage v2` (markdownV2, 31 roles) with the donor's
own `DocumentThemeResolver.resolveSaved` and writes its resolved wire.
`main.swift` is the only file that is not a donor copy.
See Docs/NR09B7A-CANONICAL-DEFAULT.md.

```sh
python3 Scripts/generate-nr09b7-canonical-default.py --check
```

## Licence of the donor copies

The donor files in this package are exact copies of source from the ViewMarkdown project by the same copyright holder. They are kept byte-identical so that the qualification can compare them with the donor Git blobs, which is why they carry no SPDX header. They are provided under this repository's Apache License 2.0 (`LICENSE`), for qualification only. They are not part of any SwiftUI-MD product. See `NOTICE`.
