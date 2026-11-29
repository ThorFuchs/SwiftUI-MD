// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Closed Apple-facing family/design vocabulary, not a font file locator.
public enum SemanticNativeFontFamily: Equatable, Sendable {
    case named(String)
    case systemSans, systemSerif, systemMonospaced
}

/// Logical native font request. No font is loaded here. Availability is
/// supplied by the host's installed-family inventory; the native resolver
/// must independently verify any actual named face before using it.
public struct SemanticNativeFontPlan: Equatable, Sendable {
    public let requested: SemanticTypographyValue
    public let family: SemanticNativeFontFamily
    public let fallbackFamily: SemanticNativeFontFamily
    public let pointSize: Double
    public let usedFamilyFallback: Bool

    /// NR09B.3b RED: intentionally unimplemented.
    /// Proposed native policy: 1 logical CSS px -> 1 native logical point,
    /// not a physical inch conversion, backing scale or Dynamic Type scale.
    public static func resolve(_ typography: SemanticTypographyValue,
        availableFamilies: Set<String>) -> Self? {
        nil
    }
}
