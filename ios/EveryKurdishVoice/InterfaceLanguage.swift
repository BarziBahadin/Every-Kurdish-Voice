import Foundation

/// The app's interface language, set by the person, independent of the iPhone's own language (iOS has no Kurdish).
enum InterfaceLanguage {
    /// Written right to left. Not taken from `Locale`: iOS calls Southern Kurdish (sdh) and Hawrami (hac)
    /// left to right, which laid out system parts of the app the wrong way.
    static func isRightToLeft(_ code: String) -> Bool { ["ckb", "sdh", "hac"].contains(code) }

    /// The .lproj that holds the strings: Xcode stores Kurmanji (kmr) as ku.
    static func bundleCode(_ code: String) -> String { code == "kmr" ? "ku" : code }
}
