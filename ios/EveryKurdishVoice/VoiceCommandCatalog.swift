import Foundation

/// The words for every spoken command. Data only: CommandMatcher compares, VoiceCommands acts.
///
/// - Sorani: draft, to be checked by the owner.
/// - Kurmanji (Latin), Badini (Arabic script), Southern Kurdish, Hawrami: NOT CHECKED by a native speaker.
///   A word nobody was sure of is left out; blanks are in .scratch/voice-commands/words-to-check.md.
///
/// Each slot lists different words, dialects in the order above. The matcher already forgives wrong letters
/// and ordinary endings, so misspellings and inflected forms don't belong here.
/// Check: .scratch/voice-commands/catalog/run-tests.sh
enum VoiceCommandCatalog {
    static let all: [CommandSpec] = [messages, family, health, timers, dates, notes, places, apps, phone, older].flatMap { $0 }

    // MARK: Words shared by many commands

    private static let open = ["بکەرەوە", "بۆم بکەرەوە", "veke", "ڤەکە", "واز بکە", "کەرەوە"]
    private static let tell = ["بڵێ", "پێی بڵێ", "بنێرە", "نامە بنێرە", "bêje", "bişîne", "بێژە", "بهنێرە", "فرێکە", "بۊش", "واچە", "کیانە"]
    private static let send = ["بنێرە", "بۆی بنێرە", "هاوبەش بکە", "bişîne", "parve bike", "بهنێرە", "فرێکە", "کیانە"]
    private static let show = ["پیشان بدە", "پیشانم بدە", "نیشان بدە", "نیشانم بدە", "با ببینم", "nîşan bide", "nîşanî min bide",
                               "نیشا من بدە", "نیشان بە", "نیشان دە"]
    private static let write = ["بنووسە", "تۆمار بکە", "binivîse", "tomar bike", "بنڤیسە", "بنۊس", "بنویسە"]
    private static let delete = ["بسڕەوە", "لایبە", "پاکی بکەرەوە", "فڕێی بدە", "jê bibe", "rake", "ژێ ببە", "ڕاکە", "پاک بکە"]
    private static let bring = ["بهێنە", "بێنە", "بۆم بهێنە", "بکڕە", "bîne", "بینە", "بارە"]
    private static let again = ["دووبارە", "جارێکی تر", "دیسان", "dîsa", "careke din", "دیسا", "جارەکا دی"]
    private static let when = ["کەی", "چ کاتێک", "چ وەختێک", "سەعات چەند", "kengî", "kengê", "saet çend", "کەنگی", "سەعەت چەند"]
    private static let howMuch = ["چەند", "چەندە", "çend", "çiqas", "چەن"]
    private static let left = ["چەند ماوە", "چەندی ماوە", "چەندی تری ماوە", "çend maye", "çiqas maye", "çiqas ma", "چەند مایە", "چەن مەنیە", "چەن مەنەن"]
    /// «چەند ڕۆژ ماوە بۆ …» or «… کەیە».
    private static let leftOrWhen = ["چەند ماوە", "چەندی ماوە", "چەند ڕۆژ ماوە", "چەند ڕۆژی ماوە", "کەی", "چ کاتێک", "چ ڕۆژێک",
                                     "çend maye", "çiqas maye", "çend roj mane", "kengî", "kengê",
                                     "چەند مایە", "چەند ڕۆژ ماینە", "کەنگی", "چەن مەنیە", "چەن مەنەن"]
    private static let nearest = ["نزیکترین", "لە نزیکم", "لە کوێیە", "nêzîktirîn", "herî nêzîk", "li ku ye", "نێزیکترین", "ل کیرێیە"]
    private static let whereIs = ["لە کوێیە", "کوا", "بدۆزەرەوە", "بۆم بدۆزەرەوە", "li ku ye", "bibîne", "ل کیرێیە", "ببینە"]

    private static let medicine = ["دەرمان", "دەوا", "حەب", "derman", "heb"]
    private static let myMedicine = ["min dermanê xwe", "من دەرمانێ خۆ"]
    private static let water = ["ئاو", "av", "ئاڤ"]
    private static let bread = ["نان", "سەموون", "nan"]
    private static let doctor = ["دکتۆر", "پزیشک", "حەکیم", "doktor", "bijîşk", "نۆژدار"]
    private static let prayer = ["بانگ", "نوێژ", "nimêj", "ezan", "نڤێژ", "ئەزان"]
    private static let photos = ["وێنە", "ڕەسم", "فۆتۆ", "عەکس", "wêne", "foto", "resim", "ئەکس"]
    private static let today = ["ئەمڕۆ", "îro", "ئەڤرۆ", "ئمڕوو", "ئارۆ"]
    private static let whatDay = ["چ ڕۆژێک", "چ ڕۆژێکە", "کام ڕۆژ", "çi roj", "kîjan roj", "چ ڕۆژە", "کیژ ڕۆژە"]
    private static let note = ["تێبینی", "تێبینییەکان", "یاداشت", "نۆت", "nîşe", "not"]
    private static let list = ["لیست", "لیستە", "قایمە", "lîste"]
    private static let timer = ["تایمەر", "مونەبیه", "taymer", "demjimêr"]
    private static let bloodPressure = ["پەستانی خوێن", "زەختی خوێن", "فشاری خوێن", "پەستان", "زەخت", "فشار", "tansiyon", "pestana xwînê",
                                        "zexta xwînê", "پەستانا خوینێ", "فشارا خوینێ"]
    private static let sugar = ["شەکرە", "شەکری خوێن", "şekir", "şekirê xwînê", "قەند"]
    private static let mySaid = ["قسەکەم", "قسەکانم", "ئەوەی گوتم", "ئەوەی وتم", "نووسینەکە", "دەقەکە", "gotina min", "tiştê min got", "nivîs",
                                 "گۆتنا من", "ئاخفتنا من"]
    private static let screen = ["شاشە", "سکرین", "ekran"]
    private static let youTube = ["یوتیوب", "youtube"]
    private static let search = ["بگەڕێ", "بۆم بگەڕێ", "سێرچ بکە", "bigere", "lê bigere", "لێ بگەڕە"]

    // MARK: 5–10, 56–65 messages

    /// The rest says who it goes to: «بە کوڕەکەم بڵێ من باشم».
    private static func message(_ id: VoiceCommandID, _ title: String, _ said: [String]...) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [tell] + said, takesRest: true, careful: true)
    }

    private static let messages: [CommandSpec] = [
        message(.sendFine, "بڵێ من باشم",
                ["من باشم", "باشم", "چاکم", "حاڵم باشە", "ez baş im", "ئەز باشم", "خاسم", "خاسەنا"]),
        message(.sendCallMe, "بڵێ با پەیوەندیم پێوە بکات",
                ["پەیوەندیم پێوە بکات", "با پەیوەندیم پێوە بکات", "تەلەفۆنم بۆ بکات", "زەنگم بۆ لێ بدات", "زەنگم لێ بدات",
                 "telefonî min bike", "bila telefonî min bike", "li min bigere", "تەلەفۆنێ بۆ من بکە", "تەلەفۆنا من بکە"]),
        message(.sendOnMyWay, "بڵێ وا لە ڕێگام",
                ["لە ڕێگام", "وا لە ڕێگام", "بەڕێوەم", "وا دێم", "ez di rê de me", "ez têm", "ئەز ل ڕێکێمە", "ئەز یێ دهێم"]),
        // Asking needs its own verbs, so it doesn't use `tell` alone.
        CommandSpec(id: .sendWhereAreYou, title: "بپرسە لە کوێی",
                    slots: [["بپرسە", "لێی بپرسە", "پرسیار بکە", "بڵێ", "بنێرە", "bipirse", "jê bipirse", "bêje", "bişîne", "پسیار بکە", "بێژە", "بۊش", "پەرسە", "واچە"],
                            ["لە کوێی", "لە کوێیت", "گەیشتیتە کوێ", "tu li ku yî", "tu li ku derê yî", "تو ل کیرێی"]],
                    takesRest: true, careful: true),
        message(.sendNeedYou, "بڵێ پێویستم پێتە",
                ["پێویستم پێتە", "پێویستم بە تۆیە", "ئیشم پێتە", "کارم پێتە", "pêwîstiya min bi te heye", "hewcedariya min bi te heye",
                 "ez hewceyî te me", "ئەز پێدڤی تەمە", "من تو پێدڤی"]),
        CommandSpec(id: .sendLocation, title: "شوێنەکەم بنێرە",
                    slots: [["شوێنەکەم", "شوێنی من", "جێگاکەم", "لۆکەیشن", "cihê min", "lokasyon", "جهێ من", "یاگێم"], send],
                    takesRest: true, careful: true),
        message(.sendGoodMorning, "بڵێ بەیانیت باش", ["بەیانیت باش", "بەیانی باش", "beyanî baş", "sibe baş", "sibeha te bi xêr", "سپێدە باش"]),
        message(.sendGoodNight, "بڵێ شەوت باش", ["شەوت باش", "شەو باش", "شەوت شاد", "şev baş", "şeva te xweş", "شەڤ باش"]),
        message(.sendThanks, "بڵێ سوپاس", ["سوپاس", "زۆر سوپاس", "دەستت خۆش بێت", "مەمنوونم", "spas", "gelek spas", "سپاس", "دەستێ تە خۆش"]),
        message(.sendArrived, "بڵێ گەیشتم", ["گەیشتم", "گەیشتمە جێ", "ez gihîştim", "gihîştim", "ئەز گەهشتم", "ڕەسیم"]),
        message(.sendLate, "بڵێ دوا دەکەوم", ["دوا دەکەوم", "دوا کەوتم", "درەنگ دێم", "درەنگ دەگەم", "ez dereng mam", "ez ê dereng werim",
                                              "dereng têm", "ئەز گیرۆ بووم", "ئەز درەنگ دهێم"]),
        message(.sendDinner, "بڵێ وەرە بۆ نانی ئێوارە", ["وەرە", "با بێت", "were", "werin", "bila were"],
                ["نانی ئێوارە", "بۆ نانی ئێوارە", "نانی شەو", "شێو", "şîv", "ji bo şîvê", "xwarina êvarê", "شیڤ", "شام"]),
        message(.sendBread, "بڵێ نان بهێنە", bread, bring),
        message(.sendBringMedicine, "بڵێ دەرمانەکەم بهێنە", medicine, bring),
        message(.sendAtDoctor, "بڵێ لای دکتۆرم",
                ["لای دکتۆرم", "لە لای دکتۆرم", "لای پزیشکم", "لای حەکیمم", "li cem doktor im", "li cem bijîşk im", "li ba doktor im",
                 "ل دەڤ دکتۆریمە", "ل جەم نۆژداریمە"]),
        message(.sendUnwell, "بڵێ باش نیم",
                ["باش نیم", "چاک نیم", "حاڵم باش نییە", "نەخۆشم", "ناساغم", "ez ne baş im", "ez nexweş im", "ئەز نە باشم", "ئەز نەساخم", "خاس نیم", "خاس نیەنا"]),
    ]

    // MARK: 11–13 calls and photos

    private static let family: [CommandSpec] = [
        CommandSpec(id: .callAgain, title: "دووبارە پەیوەندی بکەرەوە",
                    slots: [again, ["پەیوەندی بکەرەوە", "پەیوەندی بکە", "تەلەفۆن بکەرەوە", "تەلەفۆن بکە", "زەنگ لێ بدەرەوە", "زەنگ لێ بدە",
                                    "telefon bike", "bang bike", "lê bigere", "تەلەفۆن ڤەکە", "گازی بکە"]],
                    careful: true),
        CommandSpec(id: .videoCall, title: "پەیوەندی ڤیدیۆیی بکە",
                    slots: [["ڤیدیۆ", "ڤیدیۆیی", "بە ڤیدیۆ", "vîdyo", "bi vîdyoyê"],
                            ["پەیوەندی", "پەیوەندی بکە", "تەلەفۆن بکە", "قسە بکەم", "telefon bike", "bang bike", "گازی بکە"]],
                    takesRest: true, careful: true),
        CommandSpec(id: .familyPhotos, title: "وێنەی خێزانەکەم پیشان بدە",
                    slots: [photos, ["خێزان", "ماڵ و منداڵ", "منداڵەکانم", "کەسوکارم", "بنەماڵە", "malbat", "zarokên min", "زارۆکێن من", "خانەوادە"], show]),
    ]

    // MARK: 14, 15, 66–72 medicine and health

    private static let health: [CommandSpec] = [
        // «خوارد» (took) and «خواردووە» (have I taken?) differ by an ending only: the closest pair in this list.
        CommandSpec(id: .tookMedicine, title: "دەرمانەکەم خوارد",
                    slots: [medicine + myMedicine, ["خوارد", "خواردم", "قووتم دا", "xwar", "خوار", "وارد"]],
                    careful: true),  // one ending away from the question below: a misheard question must not log a dose
        CommandSpec(id: .didTakeMedicine, title: "دەرمانم خواردووە؟",
                    slots: [medicine + myMedicine + ["ئایا دەرمانم", "ئایا دەرمانەکەم", "ma min dermanê xwe", "gelo min dermanê xwe", "ئەرێ من دەرمانێ خۆ"],
                            ["خواردووە", "خواردوومە", "xwariye", "خواریە"]]),
        CommandSpec(id: .writePressure, title: "پەستانی خوێنم بنووسە", slots: [bloodPressure, write], takesRest: true),
        CommandSpec(id: .showPressure, title: "پەستانی خوێنم پیشان بدە", slots: [bloodPressure, show]),
        CommandSpec(id: .writeSugar, title: "شەکرەکەم بنووسە", slots: [sugar, write], takesRest: true),
        CommandSpec(id: .showSugar, title: "شەکرەکەم پیشان بدە", slots: [sugar, show]),
        CommandSpec(id: .drankWater, title: "ئاوم خواردەوە",
                    slots: [water, ["خواردەوە", "خواردمەوە", "نۆشی", "vexwar", "min vexwar", "ڤەخوار", "خواردم", "وارد"]]),
        CommandSpec(id: .waterToday, title: "چەند ئاوم خواردووەتەوە؟",
                    slots: [howMuch, water, ["خواردووەتەوە", "خواردۆتەوە", "خواردەوە", "vexwar", "vexwariye", "ڤەخوار", "ڤەخواریە", "خواردمە"]]),
        CommandSpec(id: .doctorVisit, title: "کەی دکتۆرم هەیە؟",
                    slots: [["دکتۆرم هەیە", "دکتۆر", "سەردانی دکتۆر", "پزیشک", "حەکیم", "doktorê min", "bijîşkê min", "randevuya min", "doktor", "نۆژدار"], when]),
    ]

    // MARK: 4, 16–19, 81 timers and alarms

    private static let timers: [CommandSpec] = [
        CommandSpec(id: .setTimer, title: "تایمەر دابنێ",
                    slots: [timer, ["دابنێ", "بۆم دابنێ", "دەست پێ بکە", "deyne", "saz bike", "دانە", "بنە", "بنیە"]], takesRest: true),
        CommandSpec(id: .wakeMe, title: "هەڵمبستێنە",
                    slots: [["هەڵمبستێنە", "هەڵمسێنە", "لە خەو هەڵمبستێنە", "خەبەرم بکەرەوە", "بێدارم بکەرەوە",
                             "min hişyar bike", "min şiyar bike", "min ji xew rake", "من هشیار بکە", "من ژ خەو ڕاکە"]],
                    takesRest: true),
        CommandSpec(id: .stopTimer, title: "تایمەرەکە بوەستێنە",
                    slots: [timer, ["بوەستێنە", "ڕایبگرە", "بیبڕە", "بیکوژێنەوە", "rawestîne", "bisekinîne", "ڕاوەستینە"]]),
        // Nothing but "how much is left?": with any other subject another command explains more of the sentence.
        CommandSpec(id: .timeLeft, title: "چەندی ماوە؟",
                    slots: [left + ["چەند خولەکی ماوە", "چەند دەقیقەی ماوە", "تایمەرەکە چەندی ماوە", "çend deqe mane", "چەند دەقە ماینە"]]),
        CommandSpec(id: .today, title: "ئەمڕۆ چیم هەیە؟",
                    slots: [today, ["چیم هەیە", "چی هەیە", "چ کارێکم هەیە", "ئیشم چییە", "çi heye", "çi karê min heye", "من چ هەیە", "چە دێرم", "چێشم هەن"]]),
        CommandSpec(id: .stopwatch, title: "کات بژمێرە",
                    slots: [["کات", "کاتژمێر", "سەعات", "وەخت", "dem", "wext", "saet", "دەم"],
                            ["بژمێرە", "حساب بکە", "بپێوە", "bijmêre", "hesab bike", "بهژمێرە"]]),
    ]

    // MARK: 20–26, 73–80 prayer, dates and time

    private static let dates: [CommandSpec] = [
        CommandSpec(id: .nextPrayer, title: "بانگی داهاتوو کەیە؟",
                    slots: [prayer, ["داهاتوو", "داهاتوو کەیە", "دواتر", "دواتر کەیە", "ئەوەی دێت", "bê kengî ye", "a bê", "din kengî ye", "یا بهێت", "یا بهێت کەنگیە"]]),
        CommandSpec(id: .untilPrayer, title: "چەند ماوە بۆ بانگ؟", slots: [prayer, left]),
        CommandSpec(id: .qibla, title: "قیبلە لە کوێیە؟",
                    slots: [["قیبلە", "ڕووگە", "qible"],
                            ["لە کوێیە", "لە کام لایە", "بەرەو کوێیە", "پیشان بدە", "li ku ye", "li kîjan alî ye", "nîşan bide", "ل کیرێیە", "ل کیژ لایە"]]),
        CommandSpec(id: .tomorrow, title: "سبەی چ ڕۆژێکە؟", slots: [["سبەی", "سبەینێ", "sibê", "sibe", "سوبەهی", "سەوای"], whatDay]),
        CommandSpec(id: .untilNewroz, title: "چەند ماوە بۆ نەورۆز؟", slots: [["نەورۆز", "newroz"], leftOrWhen]),
        CommandSpec(id: .ramadan, title: "ڕەمەزان کەیە؟", slots: [["ڕەمەزان", "مانگی ڕۆژوو", "remezan", "meha rojiyê", "هەیڤا ڕۆژیا"], leftOrWhen]),
        CommandSpec(id: .eid, title: "جەژن کەیە؟", slots: [["جەژن", "cejn", "eyd", "جەژنێ", "عەید"], leftOrWhen]),
        CommandSpec(id: .yesterday, title: "دوێنێ چ ڕۆژێک بوو؟",
                    slots: [["دوێنێ", "duh", "دوهی", "دۊەکە", "هیزی"],
                            ["چ ڕۆژێک بوو", "چ ڕۆژ بوو", "کام ڕۆژ بوو", "çi roj bû", "kîjan roj bû", "چ ڕۆژ بی"]]),
        CommandSpec(id: .month, title: "چ مانگێکە؟",
                    slots: [["چ مانگێکە", "چ مانگە", "کام مانگە", "لە چ مانگێکداین", "çi meh e", "kîjan meh e", "em di kîjan mehê de ne", "چ هەیڤە", "کیژ هەیڤە"]]),
        CommandSpec(id: .season, title: "چ وەرزێکە؟",
                    slots: [["چ وەرزێکە", "چ وەرزە", "کام وەرزە", "لە چ وەرزێکداین", "چ فەسڵێکە", "çi demsal e", "kîjan demsal e", "çi werz e", "کیژ وەرزە"]]),
        CommandSpec(id: .sunrise, title: "کەی خۆر هەڵدێت؟",
                    slots: [["خۆر هەڵدێت", "هەتاو هەڵدێت", "خۆرهەڵاتن", "ڕۆژ هەڵدێت", "roj hiltê", "roj derdikeve", "hilatina rojê", "ڕۆژ هەلدهێت", "هەلاتنا ڕۆژێ"], when]),
        CommandSpec(id: .sunset, title: "کەی خۆر ئاوا دەبێت؟",
                    slots: [["خۆر ئاوا دەبێت", "ڕۆژ ئاوا دەبێت", "خۆرئاوابوون", "ڕۆژئاوابوون", "roj diçe ava", "roj ava dibe", "avabûna rojê", "ڕۆژ ئاڤا دبیت", "ئاڤابوونا ڕۆژێ"], when]),
        // «لە» is what tells it from "what time is it?": the country must stay in `rest`.
        CommandSpec(id: .timeAbroad, title: "لە ئەڵمانیا سەعات چەندە؟",
                    slots: [["سەعات چەندە", "ئێستا سەعات چەندە", "کات چەندە", "saet çend e", "niha saet çend e", "سەعەت چەندە", "ساعەت چەنە"], ["لە", "li", "ل", "جە"]],
                    takesRest: true),
        CommandSpec(id: .age, title: "تەمەنم چەندە؟",
                    slots: [["تەمەنم", "عومرم", "من چەند", "temenê min", "emrê min", "ez çend", "عەمرێ من", "ژیێ من", "ئەز چەند"],
                            ["چەندە", "ساڵم", "ساڵانم", "لەدایک بووم", "çend e", "salî me", "ji dayik bûme", "سالیمە", "ژ دایک بوویمە", "چەنە"]],
                    takesRest: true),
        CommandSpec(id: .untilFriday, title: "چەند ماوە بۆ هەینی؟", slots: [["هەینی", "جومعە", "înî", "roja înê", "ئەینی", "جمعە"], leftOrWhen]),
    ]

    // MARK: 27–32 notes and shopping

    private static let notes: [CommandSpec] = [
        CommandSpec(id: .writeNote, title: "تێبینییەک بنووسە", slots: [note, write], takesRest: true),
        CommandSpec(id: .showNotes, title: "تێبینییەکانم پیشان بدە", slots: [note, show]),
        CommandSpec(id: .deleteNote, title: "دوایین تێبینی بسڕەوە",
                    slots: [note, ["دوایین", "کۆتا", "ئاخیر", "dawî", "ya dawî", "دوماهیێ", "یا دوماهیێ", "ئاخرین"], delete], careful: true),
        CommandSpec(id: .addToList, title: "نان بخەرە لیستەکەم",
                    slots: [list, ["بخەرە", "بخەرە سەر", "زیاد بکە", "بنووسە", "lê zêde bike", "zêde bike", "binivîse", "têxe", "زێدە بکە", "بنڤیسە"]], takesRest: true),
        CommandSpec(id: .showList, title: "چی لە لیستەکەمدایە؟",
                    slots: [list + ["لیستەکەمدایە", "لیستەکەمدا هەیە", "lîsteya min de heye", "لیستا من دا هەیە"],
                            ["چی لە", "چی تێدایە", "چی هەیە", "پیشان بدە", "پیشانم بدە", "بخوێنەوە", "çi di", "çi heye", "nîşan bide", "bixwîne", "چ د", "چ هەیە", "نیشا من بدە", "چە ها لە"]]),
        CommandSpec(id: .clearList, title: "لیستەکەم بسڕەوە",
                    slots: [list, ["بسڕەوە", "پاکی بکەرەوە", "بەتاڵی بکەرەوە", "هەمووی لابە", "jê bibe", "paqij bike", "vala bike", "ژێ ببە", "ڤالا بکە", "پاک بکە"]], careful: true),
    ]

    // MARK: 3, 33–38, 82–87 places

    private static func near(_ id: VoiceCommandID, _ title: String, _ place: [String]) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [nearest, place])
    }

    private static let places: [CommandSpec] = [
        CommandSpec(id: .goHome, title: "بمبە بۆ ماڵەوە",
                    slots: [["ماڵەوە", "بۆ ماڵەوە", "ماڵ", "mal", "مال", "ماڵەو", "یانە"],
                            ["بمبە", "بمبەوە", "بمگەیەنە", "ڕێگای", "دەمەوێت بچمەوە", "min bibe", "riya", "من ببە", "ڕێکا"]]),
        near(.nearPharmacy, "نزیکترین دەرمانخانە", ["دەرمانخانە", "سەیدەلییە", "dermanxane", "eczane", "داروخانە"]),
        near(.nearHospital, "نزیکترین نەخۆشخانە", ["نەخۆشخانە", "خەستەخانە", "nexweşxane", "xestexane", "بیمارستان"]),
        near(.nearMosque, "نزیکترین مزگەوت", ["مزگەوت", "mizgeft", "camî", "مزگەفت"]),
        near(.nearShop, "نزیکترین دوکان", ["دوکان", "مارکێت", "سوپەرمارکێت", "بازاڕ", "dikan", "market", "مەغازە"]),
        near(.nearPetrol, "نزیکترین بەنزینخانە", ["بەنزینخانە", "بەنزین", "پەمپی بەنزین", "benzînxane", "benzîn", "پەمپ بەنزین"]),
        CommandSpec(id: .whereAmI, title: "من لە کوێم؟",
                    slots: [["من لە کوێم", "لە کوێم", "ئێستا لە کوێم", "ئێرە کوێیە", "ez li ku me", "ez li ku derê me", "ev der ku ye", "ئەز ل کیرێمە", "ئێرە کوورەیە"]]),
        near(.nearBakery, "نزیکترین نانەواخانە", ["نانەواخانە", "نانەوا", "فڕن", "nanpêjxane", "nanpêj", "firne", "نانەوایی"]),
        near(.nearBank, "نزیکترین بانک", ["بانک", "bank"]),
        near(.nearDoctor, "نزیکترین دکتۆر", doctor),
        near(.nearRestaurant, "نزیکترین چێشتخانە", ["چێشتخانە", "ڕێستۆرانت", "مەتعەم", "xwaringeh", "restoran", "خوارنگەه"]),
        near(.nearPark, "نزیکترین پارک", ["پارک", "باخچە", "park", "baxçe"]),
        CommandSpec(id: .goTo, title: "بمبە بۆ شوێنێک",
                    slots: [["بمبە بۆ", "بمگەیەنە", "چۆن بچم بۆ", "ڕێگام پیشان بدە بۆ", "min bibe", "ez çawa biçim", "من ببە"]], takesRest: true),
    ]

    // MARK: 1, 2, 39–45, 88–91 other apps and the camera

    private static func app(_ id: VoiceCommandID, _ title: String, _ name: [String]) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [name, open])
    }

    private static let apps: [CommandSpec] = [
        app(.openWhatsApp, "واتساپ بکەرەوە", ["واتساپ", "وەتساپ", "whatsapp"]),
        app(.openCamera, "کامێرا بکەرەوە", ["کامێرا", "kamera"]),
        app(.openYouTube, "یوتیوب بکەرەوە", youTube),
        app(.openFacebook, "فەیسبووک بکەرەوە", ["فەیسبووک", "فەیس", "facebook"]),
        app(.openMessenger, "مەسنجەر بکەرەوە", ["مەسنجەر", "messenger"]),
        app(.openViber, "ڤایبەر بکەرەوە", ["ڤایبەر", "viber"]),
        app(.openInstagram, "ئینستاگرام بکەرەوە", ["ئینستاگرام", "ئینستا", "instagram"]),
        app(.openTikTok, "تیکتۆک بکەرەوە", ["تیکتۆک", "tiktok"]),
        app(.openTelegram, "تێلێگرام بکەرەوە", ["تێلێگرام", "telegram"]),
        app(.openSnapchat, "سناپچات بکەرەوە", ["سناپچات", "سناپ", "snapchat"]),
        CommandSpec(id: .searchGoogle, title: "لە گووگڵ بگەڕێ", slots: [["گووگڵ", "google"], search], takesRest: true),
        CommandSpec(id: .searchYouTube, title: "لە یوتیوب بگەڕێ", slots: [youTube, search], takesRest: true),
        CommandSpec(id: .selfie, title: "وێنەی خۆم بگرە",
                    slots: [["وێنەی خۆم", "ڕەسمی خۆم", "سێلفی", "wêneyê min", "selfî", "وێنێ من", "ڕەسمێ من"],
                            ["بگرە", "بکێشە", "bikişîne", "bigire"]]),
    ]

    // MARK: 46–55, 92–100 the phone and this app

    private static let phone: [CommandSpec] = [
        CommandSpec(id: .isCharging, title: "مۆبایلەکە شەحن دەبێت؟",
                    slots: [["شەحن", "مۆبایلەکە شەحن", "شارژ", "şarj", "telefon şarj"],
                            ["دەبێت", "دەکرێت", "دەکات", "dibe", "tê kirin", "دبیت"]]),
        CommandSpec(id: .isOnline, title: "ئینتەرنێت هەیە؟",
                    slots: [["ئینتەرنێت", "نێت", "وایفای", "înternet", "wifi"], ["هەیە", "ماوە", "کار دەکات", "heye", "kar dike", "کار دکەت", "هەس", "هەن"]]),
        CommandSpec(id: .freeSpace, title: "چەند بۆشایی ماوە؟",
                    slots: [howMuch, ["بۆشایی ماوە", "بۆشایی", "جێگا ماوە", "جێگای بەتاڵ", "میمۆری ماوە", "cih maye", "cihê vala", "valahî", "جهـ مایە", "جا مەنیە"]]),
        CommandSpec(id: .biggerText, title: "نووسینەکە گەورەتر بکە",
                    slots: [["نووسین", "دەق", "خەت", "پیت", "nivîs", "tîp", "نڤیسین"],
                            ["گەورەتر بکە", "گەورە بکە", "گەورە", "mezintir bike", "mezin bike", "مەزنتر لێ بکە", "مەزن بکە", "گەورا بکە"]]),
        CommandSpec(id: .smallerText, title: "نووسینەکە بچووکتر بکە",
                    slots: [["نووسین", "دەق", "خەت", "پیت", "nivîs", "tîp", "نڤیسین"],
                            ["بچووکتر بکە", "بچووک بکە", "بچووک", "biçûktir bike", "biçûk bike", "بچیکتر لێ بکە", "بچیک بکە", "بۊچگ بکە"]]),
        CommandSpec(id: .darkScreen, title: "شاشەکە ڕەش بکە",
                    slots: [screen, ["ڕەش بکە", "ڕەش", "دۆخی شەو", "reş bike", "reş", "سیاو"]]),
        CommandSpec(id: .lightScreen, title: "شاشەکە سپی بکە",
                    slots: [screen, ["سپی بکە", "سپی", "دۆخی ڕۆژ", "spî bike", "spî", "چەرمگ", "چەرمە"]]),
        CommandSpec(id: .copyText, title: "قسەکەم کۆپی بکە",
                    slots: [mySaid, ["کۆپی بکە", "کۆپی", "لەبەری بگرەوە", "kopî bike", "kopî"]]),
        CommandSpec(id: .shareText, title: "قسەکەم بنێرە", slots: [mySaid, send], careful: true),
        CommandSpec(id: .showHistory, title: "مێژوو پیشان بدە",
                    slots: [["مێژوو", "قسەکانی پێشوو", "قسە کۆنەکان", "dîrok", "gotinên berê", "دیرۆک", "ئاخفتنێن بەرێ"], show]),
        CommandSpec(id: .magnify, title: "شتەکەم بۆ گەورە بکە",
                    slots: [["شتەکە", "شتەکەم", "زەڕەبین", "tişt", "vî tiştî", "تشت", "چشتە", "چێوە"],
                            ["بۆ گەورە بکە", "گەورە بکە", "گەورەتر بکە", "mezin bike", "mezintir bike", "مەزن بکە", "گەورا بکە"]]),
        CommandSpec(id: .findPhone, title: "مۆبایلەکەم لە کوێیە؟",
                    slots: [["مۆبایل", "تەلەفۆنەکەم", "mobîl", "telefona min", "تەلەفۆنا من"], whereIs]),
        CommandSpec(id: .dialPad, title: "ژمارەکان پیشان بدە",
                    slots: [["ژمارەکان", "ژمارە", "نمرە", "hejmar", "nimre", "ژمار"], show]),
        CommandSpec(id: .emergencyNumbers, title: "ژمارەکانی فریاکەوتن پیشان بدە",
                    slots: [["ژمارەکانی", "ژمارە", "نمرە", "hejmar", "nimre"],
                            ["فریاکەوتن", "ئیسعاف", "پۆلیس", "ئاگرکوژێنەوە", "acîl", "lezgîn", "polîs", "ambulans", "هەوارهاتن"],
                            ["پیشان بدە", "پیشانم بدە", "نیشان بدە", "چەندە", "چییە", "nîşan bide", "çi ye", "çend e", "نیشا من بدە", "چیە"]]),
        CommandSpec(id: .listenAgain, title: "دووبارە گوێ بگرە",
                    slots: [again, ["گوێ بگرە", "گوێم لێ بگرە", "guhdarî bike", "guhdariya min bike", "guh bide", "گوهدار بکە", "گوهێ خۆ بدە", "گووش بە"]]),
        CommandSpec(id: .changeDialect, title: "شێوەزار بگۆڕە",
                    slots: [["شێوەزار", "زمان", "لەهجە", "zarava", "ziman", "زاراڤ", "زوان"], ["بگۆڕە", "biguherîne", "بگوهۆڕە"]]),
        CommandSpec(id: .dollars, title: "دۆلار بکە بە دینار",
                    slots: [["دۆلار", "dolar"], ["دینار", "بە دینار", "بکە بە دینار", "چەندە", "دەکاتە چەند", "dînar", "bike dînar", "çend dînar e", "çiqas e", "چەنە"]], takesRest: true),
        CommandSpec(id: .showCommands, title: "هەموو فەرمانەکان پیشان بدە",
                    slots: [["فەرمانەکان", "هەموو فەرمانەکان", "ferman", "hemû ferman", "هەمی فەرمان"],
                            ["پیشان بدە", "پیشانم بدە", "نیشان بدە", "چین", "nîşan bide", "çi ne", "نیشا من بدە", "چنە"]]),
        // Careful: it can delete what was just added.
        CommandSpec(id: .undo, title: "پاشگەز بەرەوە",
                    slots: [["پاشگەز بەرەوە", "پاشگەز بوومەوە", "وەک خۆی لێ بکەرەوە", "بیگەڕێنەوە", "paşve vegerîne", "poşman bûm", "پەشیمان بووم", "ڤەگەڕینە"]], careful: true),
    ]

    // MARK: Requests the app had before: `canonical` goes to QuickAnswer, Calling or Reminders

    private static let callTo = ["پەیوەندی بە", "پەیوەندی", "تەلەفۆن بۆ", "تەلەفۆن", "زەنگ بۆ", "زەنگ", "بانگ", "telefonî", "telefon", "bang", "gazî", "تەلەفۆنی", "گازی"]

    /// Family words stay short: in whole sentences «کوڕەکەم» and «کچەکەم» look too much alike.
    private static func callTo(_ title: String, _ person: [String]) -> CommandSpec {
        CommandSpec(id: nil, title: title, slots: [callTo, person], careful: true, canonical: title)
    }

    private static let older: [CommandSpec] = [
        callTo("پەیوەندی بە دایکم بکە", ["دایک", "دایە", "diya min", "diya min bike", "dayik", "دەیکا من", "دایکا من", "داڵگ", "ئەدا"]),
        callTo("پەیوەندی بە باوکم بکە", ["باوک", "بابە", "bavê min", "bavê min bike", "بابێ من", "باوگ", "تاتە"]),
        callTo("پەیوەندی بە کوڕەکەم بکە", ["کوڕ", "kurê min", "kurê min bike", "کوڕێ من"]),
        callTo("پەیوەندی بە کچەکەم بکە", ["کچ", "keça min", "keça min bike", "کچا من", "دۊەت", "کناچە"]),
        callTo("پەیوەندی بە براکەم بکە", ["برا", "کاکە", "birayê min", "birayê min bike", "برایێ من"]),
        callTo("پەیوەندی بە خوشکم بکە", ["خوشک", "دادە", "xwişka min", "xwişka min bike", "خویشکا من", "خوەیشک"]),
        callTo("پەیوەندی بە ژنەکەم بکە", ["ژن", "jina min", "jina min bike", "ژنا من", "ژەنی"]),
        callTo("پەیوەندی بە مێردەکەم بکە", ["مێرد", "mêrê min", "mêrê min bike", "مێرێ من", "شۊەگەم"]),
        // One word for either spouse: Calling picks wife or husband from the user's profile.
        callTo("پەیوەندی بە هاوسەرەکەم بکە", ["هاوسەر", "خێزان", "hevjîna min", "hevsera min", "hevsera min bike", "هەڤژینا من"]),
        CommandSpec(id: nil, title: "یارمەتیم بدە",
                    slots: [["یارمەتیم بدە", "یارمەتی", "فریام کەوە", "هاوار", "alîkarî", "alîkariya min bike", "hawar", "هاریکاری", "هاریکاریا من بکە", "هەوار"]],
                    careful: true, canonical: "یارمەتیم بدە"),
        CommandSpec(id: nil, title: "چراکە هەڵکە",
                    slots: [["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "lampe"],
                            ["هەڵکە", "هەڵبکە", "پێ بکە", "داگیرسێنە", "بکەرەوە", "vêxe", "pêxe", "veke", "ڤەکە", "هەلکە"]],
                    canonical: "چراکە هەڵکە"),
        CommandSpec(id: nil, title: "چراکە بکوژێنەوە",
                    slots: [["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "lampe"],
                            ["بکوژێنەوە", "دابخە", "vemirîne", "bitefîne", "ڤەمرینە"]],
                    canonical: "چراکە بکوژێنەوە"),
        CommandSpec(id: nil, title: "شاشەکە ڕووناکتر بکە",
                    slots: [["شاشە", "ڕووناکی", "ڕووناکی شاشە", "ekran", "ronahî", "ڕووناهی"],
                            ["ڕووناکتر بکە", "زیاتر بکە", "زیاد بکە", "ڕووناکتر", "ronîtir bike", "zêde bike", "زێدە بکە"]],
                    canonical: "شاشەکە ڕووناکتر بکە"),
        CommandSpec(id: nil, title: "شاشەکە تاریکتر بکە",
                    slots: [["شاشە", "ڕووناکی", "ڕووناکی شاشە", "ekran", "ronahî", "ڕووناهی"],
                            ["تاریکتر بکە", "کەمتر بکە", "کەم بکە", "تاریکتر", "tarîtir bike", "kêm bike", "کێم بکە"]],
                    canonical: "شاشەکە تاریکتر بکە"),
        CommandSpec(id: nil, title: "سەعات چەندە؟",
                    slots: [["سەعات", "ئێستا سەعات", "کاتژمێر", "saet", "niha saet", "demjimêr", "سەعەت", "نوکە سەعەت", "ساعەت"], ["چەندە", "چەند", "çend e", "çend", "چەنە"]],
                    canonical: "سەعات چەندە"),
        CommandSpec(id: nil, title: "بەرواری ئەمڕۆ چەندە؟",
                    slots: [["بەروار", "بەرواری ئەمڕۆ", "تاریخ", "dîroka îro", "dîrok", "بەروارێ ئەڤرۆ"], ["چەندە", "چییە", "çi ye", "çend e", "چەنە"]],
                    canonical: "بەرواری ئەمڕۆ چەندە"),
        CommandSpec(id: nil, title: "ئەمڕۆ چ ڕۆژێکە؟", slots: [today, whatDay], canonical: "ئەمڕۆ چ ڕۆژێکە"),
        CommandSpec(id: nil, title: "کاتی بانگ",
                    slots: [prayer, ["کاتی", "کاتەکانی", "کەی", "سەعات چەند", "demên", "wextê", "kengî", "دەمێن", "کەنگی"]], canonical: "کاتی بانگ"),
        CommandSpec(id: nil, title: "پاتری چەندی ماوە؟",
                    slots: [["پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"], ["چەندی ماوە", "چەند ماوە", "چەندە", "çiqas maye", "çend e", "چەند مایە", "چەن مەنیە"]],
                    canonical: "پاتری چەندی ماوە"),
        CommandSpec(id: nil, title: "بیرخستنەوەکانم چین؟",
                    slots: [["بیرخستنەوەکان", "بیرخستنەوە", "bîranîn", "bîrxistin", "بیرئینان"],
                            ["چین", "پیشان بدە", "پیشانم بدە", "بخوێنەوە", "çi ne", "nîşan bide", "bixwîne", "چنە", "نیشا من بدە"]],
                    canonical: "بیرخستنەوەکانم چین"),
    ]
}
