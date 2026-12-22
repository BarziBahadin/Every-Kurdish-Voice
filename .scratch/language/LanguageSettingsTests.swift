// Mac tests for LanguageSettings.swift. Run: .scratch/language/run-tests.sh
import Foundation

@main
struct LanguageSettingsTests {
    static func main() {
        var failures = 0, checks = 0
        func expect(_ name: String, _ ok: Bool) { checks += 1; if !ok { failures += 1; print("FAIL \(name)") } }
        func fresh() -> UserDefaults {
            let name = "ekv-language-\(UUID())"
            return UserDefaults(suiteName: name)!
        }

        // Slice 1: first launch, stored choice, change later
        let store = fresh()
        var settings = LanguageSettings(store: store)
        expect("Sorani by default", settings.current == .sorani)
        expect("first launch asks", settings.needsFirstChoice)
        settings.choose(.badini)
        expect("choice applies", settings.current == .badini && !settings.needsFirstChoice)
        expect("choice survives restart", LanguageSettings(store: store).current == .badini)
        settings.choose(.hawrami)
        expect("can change later", LanguageSettings(store: store).current == .hawrami)
        expect("five choices, Sorani first", KurdishVariety.allCases == [.sorani, .kurmanji, .badini, .southern, .hawrami])
        // Slice 2: model, voice and reply dialect per variety (facts: SpeechModel cases in the app, .scratch/tts on the spoken-replies branch)
        expect("recognisers", KurdishVariety.allCases.map(\.recognizer) == ["soraniLive", "kurmanji", "kurmanji", "southern", "hawrami"])
        expect("Sorani falls back to Meta CTC", KurdishVariety.sorani.fallbackRecognizer == "omniASR" && KurdishVariety.kurmanji.fallbackRecognizer == nil)
        expect("voices", KurdishVariety.allCases.map(\.voice) == ["sorani", "kurmanji", "kurmanji", "sorani", "sorani"])
        expect("reply dialects", KurdishVariety.allCases.map(\.replyDialect) == [.sorani, .kurmanji, .badini, .sorani, .sorani])
        expect("language codes", KurdishVariety.allCases.map(\.code) == ["ckb", "kmr", "kmr", "sdh", "hac"])
        expect("names in their own words", KurdishVariety.allCases.map(\.name) == ["سۆرانی", "Kurmancî", "بادینی", "کوردیی باشووری", "هەورامی"])
        // Slice 3: switch when a different dialect is heard, asking once
        var auto = LanguageSettings(store: fresh())
        expect("uncertain stays", auto.heard(nil) == .stay)
        expect("same stays", auto.heard(.sorani) == .stay)
        expect("one sentence isn't enough", auto.heard(.kurmanji) == .stay)
        expect("second in a row asks", auto.heard(.kurmanji) == .ask(.kurmanji))
        expect("no second question while waiting", auto.heard(.kurmanji) == .stay)
        auto.answerSwitch(yes: true)
        expect("yes switches", auto.current == .kurmanji && auto.pendingSwitch == nil)

        let declineStore = fresh()
        var careful = LanguageSettings(store: declineStore)
        careful.choose(.sorani)
        _ = careful.heard(.hawrami)
        expect("asks about Hawrami", careful.heard(.hawrami) == .ask(.hawrami))
        careful.answerSwitch(yes: false)
        expect("no keeps the language", careful.current == .sorani)
        _ = careful.heard(.hawrami)
        expect("never asks twice", careful.heard(.hawrami) == .stay)
        var restarted = LanguageSettings(store: declineStore)
        _ = restarted.heard(.hawrami)
        expect("the no survives restart", restarted.heard(.hawrami) == .stay)
        _ = restarted.heard(.southern)
        expect("other dialects can still ask", restarted.heard(.southern) == .ask(.southern))
        restarted.answerSwitch(yes: false)
        restarted.choose(.sorani)
        _ = restarted.heard(.hawrami)
        expect("choosing by hand forgets the no", restarted.heard(.hawrami) == .ask(.hawrami))

        var streak = LanguageSettings(store: fresh())
        _ = streak.heard(.kurmanji)
        expect("a different dialect restarts the count", streak.heard(.southern) == .stay)
        expect("then two in a row asks", streak.heard(.southern) == .ask(.southern))
        var gaps = LanguageSettings(store: fresh())
        _ = gaps.heard(.kurmanji); _ = gaps.heard(nil)
        expect("uncertain doesn't break the count", gaps.heard(.kurmanji) == .ask(.kurmanji))

        var family = LanguageSettings(store: fresh())
        family.choose(.badini)
        _ = family.heard(.kurmanji)
        expect("Badini user isn't moved to Kurmanji", family.heard(.kurmanji) == .stay)
        family.choose(.kurmanji)
        _ = family.heard(.badini)
        expect("Kurmanji user isn't moved to Badini", family.heard(.badini) == .stay)

        expect("question in Sorani", LanguageSettings.switchQuestion(to: .sorani).contains("سۆرانی") && LanguageSettings.switchQuestion(to: .sorani).contains("بەڵێ"))
        expect("question in Kurmanji", LanguageSettings.switchQuestion(to: .kurmanji).contains("Kurmancî") && LanguageSettings.switchQuestion(to: .kurmanji).contains("erê"))
        expect("question in Badini", LanguageSettings.switchQuestion(to: .badini).contains("بادینی") && LanguageSettings.switchQuestion(to: .badini).contains("ئەرێ"))
        expect("question for Hawrami names it", LanguageSettings.switchQuestion(to: .hawrami).contains("هەورامی"))
        // Slice 4: what was heard, from the recogniser the app picked and the text it wrote
        expect("live Sorani", KurdishVariety.heard(recognizer: "soraniLive", text: "بیرم بخەرەوە") == .sorani)
        expect("Meta CTC is Sorani", KurdishVariety.heard(recognizer: "omniASR", text: "سڵاو") == .sorani)
        expect("Kurmanji Latin", KurdishVariety.heard(recognizer: "kurmanji", text: "Bîne bîra min saet 5") == .kurmanji)
        expect("Badini Arabic script", KurdishVariety.heard(recognizer: "kurmanji", text: "بینە بیرا من سەعەت پێنج") == .badini)
        expect("Southern", KurdishVariety.heard(recognizer: "southern", text: "x") == .southern)
        expect("Hawrami", KurdishVariety.heard(recognizer: "hawrami", text: "x") == .hawrami)
        expect("automatic and unsure is nil", KurdishVariety.heard(recognizer: "automatic", text: "x") == nil)
        expect("empty text is nil", KurdishVariety.heard(recognizer: "kurmanji", text: " ") == nil)
        expect("every recogniser maps back", KurdishVariety.allCases.allSatisfy { KurdishVariety.heard(recognizer: $0.recognizer, text: "Ez") != nil })

        // Slice 5: which speech model listens, for each dialect, installed files and model picked by hand
        let all: Set<String> = ["automatic", "omniASR", "soraniLive", "kurmanji", "southern", "hawrami"]
        let noLive = all.subtracting(["soraniLive"])
        let noOmni = all.subtracting(["omniASR", "automatic"])
        let bundled: Set<String> = ["hawrami"]  // a fresh install without any copied files
        typealias Row = (variety: KurdishVariety, picked: String?, installed: Set<String>, want: String)
        let rows: [Row] = [
            (.sorani, nil, all, "soraniLive"), (.sorani, nil, noOmni, "soraniLive"),
            (.sorani, nil, noLive, "omniASR"), (.sorani, nil, bundled, "soraniLive"),  // missing: the app says so
            (.kurmanji, nil, all, "kurmanji"), (.badini, nil, all, "kurmanji"),
            (.southern, nil, all, "southern"), (.hawrami, nil, all, "hawrami"),
            (.kurmanji, nil, bundled, "kurmanji"), (.badini, nil, bundled, "kurmanji"),
            (.southern, nil, bundled, "southern"), (.hawrami, nil, bundled, "hawrami"),
            // Picked by hand: kept while its files are there
            (.sorani, "omniASR", all, "omniASR"), (.sorani, "automatic", all, "automatic"),
            (.sorani, "hawrami", all, "hawrami"), (.kurmanji, "soraniLive", all, "soraniLive"),
            (.badini, "automatic", all, "automatic"), (.southern, "omniASR", all, "omniASR"),
            (.hawrami, "kurmanji", all, "kurmanji"),
            // Its files are gone: back to the dialect's own model
            (.sorani, "automatic", noOmni, "soraniLive"), (.sorani, "soraniLive", noLive, "omniASR"),
            (.kurmanji, "omniASR", noOmni, "kurmanji"), (.hawrami, "southern", bundled, "hawrami"),
            (.sorani, "a model from an old version", all, "soraniLive"),
        ]
        for row in rows {
            let got = row.variety.model(picked: row.picked, installed: row.installed)
            expect("\(row.variety) picked \(row.picked ?? "nothing") of \(row.installed.sorted()): \(got), want \(row.want)", got == row.want)
        }

        // Slice 6: the picked model is remembered until a dialect is chosen
        let pickStore = fresh()
        var picking = LanguageSettings(store: pickStore)
        expect("nothing picked at first", picking.pickedModel == nil)
        picking.pickedModel = "automatic"
        expect("the pick survives restart", LanguageSettings(store: pickStore).pickedModel == "automatic")
        _ = picking.heard(.hawrami); _ = picking.heard(.hawrami)
        picking.answerSwitch(yes: false)
        expect("a no keeps the pick", picking.pickedModel == "automatic")
        picking.choose(.sorani)
        expect("choosing a dialect clears the pick", LanguageSettings(store: pickStore).pickedModel == nil)
        picking.pickedModel = "automatic"
        _ = picking.heard(.kurmanji); _ = picking.heard(.kurmanji)
        picking.answerSwitch(yes: true)
        expect("a yes to switching clears it too", picking.pickedModel == nil && picking.current == .kurmanji)

        // Slice 7: who may get Latin letters from OmniASR
        expect("Latin only for Kurmanji and Badini", KurdishVariety.allCases.filter { $0.keepsLatin(model: "omniASR") } == [.kurmanji, .badini])
        expect("Detect automatically keeps Latin", KurdishVariety.allCases.allSatisfy { $0.keepsLatin(model: "automatic") })

        print("\(checks - failures)/\(checks) passed")
        exit(failures == 0 ? 0 : 1)
    }
}
