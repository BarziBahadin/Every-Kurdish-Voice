// RTL check: the interface direction for each app language. Run from the repo root:
// swiftc ios/EveryKurdishVoice/InterfaceLanguage.swift .scratch/rtl/main.swift -o /tmp/rtl-check && /tmp/rtl-check
import Foundation

var failures = 0
func check(_ name: String, _ ok: Bool) { if !ok { failures += 1 }; print(ok ? "ok   \(name)" : "FAIL \(name)") }

// Sorani, Southern Kurdish and Hawrami are written right to left; Kurmanji (Latin) and English left to right.
for code in ["ckb", "sdh", "hac"] { check("\(code) is right to left", InterfaceLanguage.isRightToLeft(code)) }
for code in ["kmr", "en"] { check("\(code) is left to right", !InterfaceLanguage.isRightToLeft(code)) }
// The bug: iOS's own Locale calls sdh and hac left to right, so UIKit parts laid them out LTR.
check("iOS Locale gets sdh wrong (why we don't use it)", Locale.Language(identifier: "sdh").characterDirection != .rightToLeft)
// Strings for Kurmanji live in ku.lproj.
check("kmr strings are ku", InterfaceLanguage.bundleCode("kmr") == "ku")
check("bundle has each language", ["ckb", "kmr", "sdh", "hac", "en"].allSatisfy {
    Bundle.preferredLocalizations(from: ["en", "ckb", "ku", "sdh", "hac"], forPreferences: [InterfaceLanguage.bundleCode($0)]) == [InterfaceLanguage.bundleCode($0)]
})

print(failures == 0 ? "all pass" : "\(failures) failed")
exit(failures == 0 ? 0 : 1)
