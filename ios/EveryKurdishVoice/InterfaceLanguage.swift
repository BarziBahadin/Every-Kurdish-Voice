import Foundation

/// The app's interface language, set by the person, independent of the iPhone's own language (iOS has no Kurdish).
enum InterfaceLanguage {
    /// Written right to left. Not taken from `Locale`: iOS calls Southern Kurdish (sdh) and Hawrami (hac)
    /// left to right, which laid out system parts of the app the wrong way.
    static func isRightToLeft(_ code: String) -> Bool { ["ckb", "sdh", "hac"].contains(code) }

    /// The .lproj that holds the strings: Xcode stores Kurmanji (kmr) as ku.
    static func bundleCode(_ code: String) -> String { code == "kmr" ? "ku" : code }

    /// For `AppleLanguages`: the person's language, then English. With only an unsupported code, iOS picks
    /// its own fallback for system text; English as the explicit second choice rules out any other language.
    static func preferredLanguages(_ code: String) -> [String] {
        code == "en" ? ["en"] : [bundleCode(code), "en"]
    }
}
