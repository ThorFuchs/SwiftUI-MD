# Contributing

SwiftUI-MD is developed in scoped waves (see `Docs/ROADMAP.md` and `AGENTS.md`). Each wave is one branch and one reviewable pull request, with failing tests first and the implementation second.

- **Issues** with a minimal Markdown input are welcome, for rendering differences, accessibility problems or crashes.
- **Pull requests** are welcome for focused fixes. Larger changes need a scoped decision first; please open an issue to discuss them.
- **Tests:** `swift test` runs the portable tests on Linux and macOS. Native rendering tests need macOS with the Xcode version named in `.github/workflows/core.yml`.
- **Public API:** a change must update `Docs/API/*.api.txt` in the same commit (`Scripts/public-api.py`).
- **License:** contributions are accepted under the Apache License 2.0 (`LICENSE`).
