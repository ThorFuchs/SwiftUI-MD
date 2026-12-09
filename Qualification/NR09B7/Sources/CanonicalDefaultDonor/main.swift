// SPDX-License-Identifier: Apache-2.0
// Not a donor file. Resolves the shipped canonical V2 default with the exact
// donor resolver and writes its Encodable resolved wire, keys sorted.
import Foundation
import ViewMarkdownPublication

let theme = try DocumentThemeResolver.resolveSaved(ThemeStudioBuiltins.coverageDefault)
precondition(theme.profile == .markdownV2, "Canonical default must use the markdownV2 profile")
let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys]
FileHandle.standardOutput.write(try encoder.encode(theme))
