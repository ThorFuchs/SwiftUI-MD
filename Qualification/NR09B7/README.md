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
