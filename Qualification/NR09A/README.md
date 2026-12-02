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
