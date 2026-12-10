// SPDX-License-Identifier: Apache-2.0
#if Highlighting && canImport(SwiftHighlight)
import SwiftHighlight
#endif
#if AppleEngine && canImport(AppleOnlyEngine)
import AppleOnlyEngine
#endif

/// What this build compiled in: trait conditions and the engine modules
/// actually linked. The probe consumers print both.
public enum TraitProbe {
    public static var report: String {
        var traits: [String] = []
        #if Highlighting
        traits.append("Highlighting")
        #endif
        #if AppleEngine
        traits.append("AppleEngine")
        #endif
        var engines: [String] = []
        #if Highlighting && canImport(SwiftHighlight)
        engines.append("SwiftHighlight")
        #endif
        #if AppleEngine && canImport(AppleOnlyEngine)
        engines.append(AppleOnlyEngine.name)
        #endif
        return "traits=" + traits.joined(separator: ",") + " engines=" + engines.joined(separator: ",")
    }
}
