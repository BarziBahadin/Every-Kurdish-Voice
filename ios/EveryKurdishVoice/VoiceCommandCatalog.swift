import Foundation

/// The words for every spoken command. Data only: CommandMatcher compares, VoiceCommands acts.
///
/// - Sorani: draft, to be checked by the owner.
/// - Kurmanji (Latin), Badini (Arabic script), Southern Kurdish, Hawrami: NOT CHECKED by a native speaker.
///   A word nobody was sure of is left out; blanks are in .scratch/voice-commands/words-to-check.md.
///
/// Each slot lists different words, dialects in the order above: synonyms, polite forms («بکەیتەوە») and other word order.
/// The matcher already forgives wrong letters, ordinary endings and «تکایە», so misspellings don't belong here. It compares only the
/// wordings closest to what was said, so more of them cost little time.
/// Check: .scratch/voice-commands/catalog/run-tests.sh
enum VoiceCommandCatalog {
    static let all: [CommandSpec] = groups.flatMap(\.specs) + otherWays

    /// What "What can I say?" shows, in this order.
    static let groups: [(title: String, kurmanji: String, specs: [CommandSpec])] = [
        ("پەیوەندی و یارمەتی", "Telefon û alîkarî", calls + family),
        ("نامە", "Peyam", messages),
        ("دەرمان و تەندروستی", "Derman û tenduristî", health),
        ("تایمەر و بیرخستنەوە", "Taymer û bîranîn", timers + oldReminders),
        ("کات، بانگ و ڕۆژژمێر", "Dem, nimêj û salname", oldTime + dates),
        ("لیست، تێبینی و پارە", "Lîste, not û pere", notes),
        ("دەربارەی من و خێزانەکەم", "Li ser min û malbata min", about),
        ("شوێن و ڕێگا", "Cih û rê", places),
        ("بەرنامەکانی تر", "Bernameyên din", apps),
        ("مۆبایلەکەم", "Telefona min", oldPhone + phone),
        ("حساب", "Hesab", sums),
        ("کاتی خۆش", "Dema xweş", pleasant),
    ].map { title, latin, specs in
        (title, latin, specs.map { spec in
            var spec = spec
            spec.kurmanji = spec.id.map { kurmanji[$0]! } ?? kurmanjiOlder[spec.title]
            return spec
        })
    }

    /// The first things to try, chosen by judgement, not from usage data.
    static let useful: [CommandSpec] = {
        let ids: [VoiceCommandID] = [.sendFine, .nextPrayer, .tookMedicine, .wakeMe, .addToList, .goHome, .nearPharmacy, .findPhone]
        let old = ["پەیوەندی بە کوڕەکەم بکە", "یارمەتیم بدە", "سەعات چەندە؟", "چراکە هەڵکە"]
        return all.filter { $0.canonical != nil && old.contains($0.title) } + ids.compactMap { id in all.first { $0.id == id } }
    }()

    // MARK: Kurmanji titles, NOT CHECKED by a native speaker. The same sentences as in words-to-check.md.

    private static let kurmanji: [VoiceCommandID: String] = [
        .openWhatsApp: "WhatsApp veke", .openCamera: "Kamera veke", .goHome: "Min bibe malê", .setTimer: "Taymer deyne", .sendFine: "Bêje ez baş im",
        .sendCallMe: "Bêje bila telefonî min bike", .sendOnMyWay: "Bêje ez di rê de me", .sendWhereAreYou: "Bipirse tu li ku yî",
        .sendNeedYou: "Bêje pêwîstiya min bi te heye", .sendLocation: "Cihê min bişîne", .callAgain: "Dîsa telefon bike",
        .videoCall: "Bi vîdyoyê telefon bike", .familyPhotos: "Wêneyên malbatê nîşan bide", .tookMedicine: "Min dermanê xwe xwar",
        .didTakeMedicine: "Ma min dermanê xwe xwariye?", .wakeMe: "Min hişyar bike", .stopTimer: "Taymer rawestîne", .timeLeft: "Çiqas maye?",
        .today: "Îro çi heye?", .nextPrayer: "Nimêja bê kengî ye?", .untilPrayer: "Çiqas maye ji bo nimêjê?", .qibla: "Qible li ku ye?",
        .tomorrow: "Sibê çi roj e?", .untilNewroz: "Çiqas maye ji bo Newrozê?", .ramadan: "Remezan kengî ye?", .eid: "Cejn kengî ye?",
        .writeNote: "Nîşeyekê binivîse", .showNotes: "Nîşeyên min nîşan bide", .deleteNote: "Nîşeya dawî jê bibe",
        .addToList: "Nan li lîsteyê zêde bike", .showList: "Çi di lîsteya min de heye?", .clearList: "Lîsteya min jê bibe",
        .nearPharmacy: "Dermanxaneya herî nêzîk", .nearHospital: "Nexweşxaneya herî nêzîk", .nearMosque: "Mizgefta herî nêzîk",
        .nearShop: "Dikana herî nêzîk", .nearPetrol: "Benzînxaneya herî nêzîk", .whereAmI: "Ez li ku me?", .openYouTube: "YouTube veke",
        .openFacebook: "Facebook veke", .openMessenger: "Messenger veke", .openViber: "Viber veke", .openInstagram: "Instagram veke",
        .openTikTok: "TikTok veke", .selfie: "Wêneyê min bikişîne", .isCharging: "Telefon şarj dibe?", .isOnline: "Înternet heye?",
        .freeSpace: "Çiqas cih maye?", .biggerText: "Nivîsê mezintir bike", .smallerText: "Nivîsê biçûktir bike", .darkScreen: "Ekranê reş bike",
        .lightScreen: "Ekranê spî bike", .copyText: "Gotina min kopî bike", .shareText: "Gotina min bişîne", .showHistory: "Dîrokê nîşan bide",
        .sendGoodMorning: "Bêje sibe baş", .sendGoodNight: "Bêje şev baş", .sendThanks: "Bêje spas", .sendArrived: "Bêje ez gihîştim",
        .sendLate: "Bêje ez ê dereng werim", .sendDinner: "Bêje were ji bo şîvê", .sendBread: "Bêje nan bîne",
        .sendBringMedicine: "Bêje dermanê min bîne", .sendAtDoctor: "Bêje ez li cem doktor im", .sendUnwell: "Bêje ez ne baş im",
        .writePressure: "Tansiyona min binivîse", .showPressure: "Tansiyona min nîşan bide", .writeSugar: "Şekirê min binivîse",
        .showSugar: "Şekirê min nîşan bide", .drankWater: "Min av vexwar", .waterToday: "Min çiqas av vexwar?",
        .doctorVisit: "Randevuya min kengî ye?", .yesterday: "Duh çi roj bû?", .month: "Kîjan meh e?", .season: "Kîjan demsal e?",
        .sunrise: "Kengî roj hiltê?", .sunset: "Kengî roj diçe ava?", .timeAbroad: "Li Almanya saet çend e?", .age: "Ez çend salî me?",
        .untilFriday: "Çiqas maye ji bo înî?", .stopwatch: "Dem bijmêre", .nearBakery: "Nanpêjxaneya herî nêzîk", .nearBank: "Banka herî nêzîk",
        .nearDoctor: "Doktorê herî nêzîk", .nearRestaurant: "Restorana herî nêzîk", .nearPark: "Parka herî nêzîk", .goTo: "Min bibe cihekî",
        .openTelegram: "Telegram veke", .openSnapchat: "Snapchat veke", .searchGoogle: "Li Google bigere", .searchYouTube: "Li YouTube bigere",
        .magnify: "Vî tiştî mezin bike", .findPhone: "Telefona min li ku ye?", .dialPad: "Hejmaran nîşan bide",
        .emergencyNumbers: "Hejmarên acîl nîşan bide", .listenAgain: "Dîsa guhdarî bike", .changeDialect: "Zarava biguherîne",
        .dollars: "100 dolar çend dînar e?", .showCommands: "Hemû fermanan nîşan bide", .undo: "Paşve vegerîne",
        .sendHowAreYou: "Bêje tu çawa yî", .sendWhenComing: "Bipirse tu kengî têyî", .sendComeHere: "Bêje were cem min",
        .sendMissYou: "Bêje min bêriya te kiriye", .sendHappyEid: "Bêje cejna te pîroz be", .sendHappyNewroz: "Bêje Newroza te pîroz be",
        .sendHappyBirthday: "Bêje rojbûna te pîroz be", .sendCondolence: "Bêje serê te sax be", .sendGetWell: "Bêje derbasbûyî be",
        .sendAtHome: "Bêje ez li malê me", .sendCantTalk: "Bêje ez niha nikarim biaxivim", .sendCallLater: "Bêje ez ê paşê telefonî te bikim",
        .sendPickMeUp: "Bêje were min bibe", .sendWater: "Bêje av bîne", .nearDentist: "Doktorê diranan ê herî nêzîk",
        .nearOptician: "Berçavkfiroşê herî nêzîk", .nearPolice: "Polîsxaneya herî nêzîk", .nearCafe: "Çayxaneya herî nêzîk", .nearHotel: "Otêla herî nêzîk",
        .nearToilet: "Tuwaleta herî nêzîk", .nearBusStation: "Otogara herî nêzîk", .nearButcher: "Qesabê herî nêzîk", .nearGreengrocer: "Fêkîfiroşê herî nêzîk",
        .nearMechanic: "Mekanîkê herî nêzîk", .nearBarber: "Berberê herî nêzîk", .nearExchange: "Sarrafê herî nêzîk", .saveCar: "Min erebeya xwe li vir danî",
        .findCar: "Erebeya min li ku ye?", .saveHome: "Vê derê wek mala min tomar bike", .openWeather: "Hewa çawa ye?", .openCalendar: "Salnameyê veke",
        .openPhotos: "Albûma wêneyan veke", .openMusic: "Muzîkê veke", .openMessages: "Peyaman veke", .openEmail: "Emailê veke",
        .openGoogleMaps: "Google Maps veke", .openTranslate: "Wergêra Google veke", .openBrowser: "Înternetê veke", .volume: "Dengî bilind bike",
        .keepScreenOn: "Bila ekran vekirî bimîne", .letScreenSleep: "Bila ekran bi xwe vemire", .normalText: "Nivîsê asayî bike",
        .openSettings: "Mîhengan veke", .dayAfterTomorrow: "Dusibe çi roj e?", .weekdayOf: "15ê Adarê çi roj e?", .dayOrNight: "Niha şev e an roj e?",
        .untilNewYear: "Çiqas maye ji bo serê salê?", .saveBirthday: "Rojbûnekê binivîse", .birthdays: "Rojbûnan nîşan bide",
        .eidFitr: "Cejna Remezanê kengî ye?", .eidAdha: "Cejna Qurbanê kengî ye?", .mawlid: "Mewlûd kengî ye?", .ashura: "Aşûra kengî ye?",
        .arafah: "Roja Erefê kengî ye?", .hijriNewYear: "Serê sala hicrî kengî ye?", .iftar: "Fitar kengî ye?", .suhoor: "Paşîv heta kengî ye?",
        .extendTimer: "Li taymerê zêde bike", .showWake: "Alarma min kengî ye?", .cancelWake: "Alarma min rake", .percent: "Ji sedî çend dike?",
        .discount: "Bi daxistinê çend e?", .split: "Pere li kesan parve bike", .zakat: "Zekat çend e?", .miles: "Mîl çend kîlometre ye?",
        .pounds: "Pawnd çend kîlo ye?", .fahrenheit: "Fahrenheit çend Celsius e?", .mithqal: "Misqal çend gram e?", .donum: "Donim çend metre ye?",
        .euros: "100 euro çend dînar e?", .writeWeight: "Kêşa min binivîse", .showWeight: "Kêşa min nîşan bide", .writeTemperature: "Germahiya min binivîse",
        .showTemperature: "Germahiya min nîşan bide", .writePain: "Êşa min binivîse", .showPain: "Êşên min nîşan bide", .writeSleep: "Xewa min binivîse",
        .showSleep: "Xewa min nîşan bide", .writeSteps: "Gavên min binivîse", .showSteps: "Gavên min nîşan bide", .writePulse: "Lêdana dilê min binivîse",
        .showPulse: "Lêdana dilê min nîşan bide", .writeDoctorQuestion: "Pirsekê ji bo doktor binivîse", .showDoctorQuestions: "Pirsên ji bo doktor nîşan bide",
        .writeBloodGroup: "Koma xwîna min binivîse", .showBloodGroup: "Koma xwîna min çi ye?", .healthSummary: "Tomarên tenduristiya min nîşan bide",
        .shareHealth: "Tomarên tenduristiya min bişîne", .removeFromList: "Ji lîsteyê derxe", .shareList: "Lîsteya min bişîne",
        .readLastNote: "Nîşeya dawî bixwîne", .findNote: "Nîşeyekê bibîne", .shareNote: "Nîşeya min bişîne", .clearNotes: "Hemû nîşeyên min jê bibe",
        .rememberThing: "Bila li bîra te be", .whereThing: "Min li ku danî?", .writeDebt: "Deyn binivîse", .showDebts: "Deynan nîşan bide",
        .deleteDebt: "Deynê dawî jê bibe", .writeSpending: "Xercê binivîse", .showSpending: "Xercê vê mehê çiqas e?", .deleteSpending: "Xercê dawî jê bibe",
        .saveMyNumber: "Hejmara min a xwe binivîse", .showMyNumber: "Hejmara min a xwe çend e?", .saveAddress: "Navnîşana min binivîse",
        .showAddress: "Navnîşana min çi ye?", .familyNames: "Malbata min kî ne?", .familyNumber: "Hejmara kurê min çend e?", .proverb: "Gotineke pêşiyan bêje",
        .riddle: "Mamikekê bêje", .riddleAnswer: "Bersiva mamikê çi ye?", .story: "Çîrokekê bêje", .dice: "Zaran bavêje", .coin: "Şêr an xet",
    ]
    /// For the requests the app already had; its older code understands them as said.
    private static let kurmanjiOlder = [
        "پەیوەندی بە دایکم بکە": "Telefonî dayika min bike",
        "پەیوەندی بە باوکم بکە": "Telefonî bavê min bike",
        "پەیوەندی بە کوڕەکەم بکە": "Telefonî kurê min bike",
        "پەیوەندی بە کچەکەم بکە": "Telefonî keça min bike",
        "پەیوەندی بە براکەم بکە": "Telefonî birayê min bike",
        "پەیوەندی بە خوشکم بکە": "Telefonî xwişka min bike",
        "پەیوەندی بە ژنەکەم بکە": "Telefonî jina min bike",
        "پەیوەندی بە مێردەکەم بکە": "Telefonî mêrê min bike",
        "پەیوەندی بە هاوسەرەکەم بکە": "Telefonî hevsera min bike",
        "یارمەتیم بدە": "Alîkariya min bike",
        "چراکە هەڵکە": "Çirayê vêxe",
        "چراکە بکوژێنەوە": "Çirayê vemirîne",
        "شاشەکە ڕووناکتر بکە": "Ekranê ronîtir bike",
        "شاشەکە تاریکتر بکە": "Ekranê tarîtir bike",
        "سەعات چەندە؟": "Saet çend e?",
        "بەرواری ئەمڕۆ چەندە؟": "Dîroka îro çi ye?",
        "ئەمڕۆ چ ڕۆژێکە؟": "Îro çi roj e?",
        "کاتی بانگ": "Demên nimêjê",
        "پاتری چەندی ماوە؟": "Batarya çiqas maye?",
        "بیرخستنەوەکانم چین؟": "Bîranînên min çi ne?",
    ]

    // MARK: Words shared by many commands

    private static let open = ["بکەرەوە", "بۆم بکەرەوە", "بکەیتەوە", "بیکەیتەوە", "بکەوە", "بۆم بکەوە", "دایبخە سەر شاشە", "بچۆ ناو", "بچۆ سەر", "ئیش پێ بکە",
                               "ببینم", "سەیری بکەم", "veke", "vekî", "vebike", "biçe", "bikeve", "ka em lê binêrin", "bila vebe", "binêrim", "li xwe binêrim",
                               "here nav", "here ser", "derbasî", "bide destpêkirin", "ڤەکە", "ڤەکەی", "واز بکە", "بازی بکە", "کەرەوە"]
    private static let tell = ["بڵێ", "پێی بڵێ", "بڵێیت", "پێی بڵێیت", "بنێرە", "بۆی بنێرە", "نامە بنێرە", "نامەیەک بنێرە", "بنووسە بۆ", "خەبەری بدەرێ",
                               "پێی ڕابگەیەنە", "بنووسە", "نامە بۆ", "نامەیەک بۆ", "مەسجێک بۆ", "مەسج بنێرە", "پەیامێک بۆ", "بگەیەنە", "پێی بگەیەنە", "بنڤیسە",
                               "bêje", "bibêje", "jê re bêje", "bişîne", "peyamê bişîne", "binivîse ji bo", "binivîse", "peyamekê ji bo", "peyam ji", "peyamek ji",
                               "jê re binivîse", "rêke", "بێژە", "بێژیە", "بهنێرە", "فرێکە", "بۊش", "پێی بۊش", "واچە", "کیانە پەی"]
    private static let send = ["بنێرە", "بۆی بنێرە", "بنێریت", "هاوبەش بکە", "ڕەوانە بکە", "ناردن", "شەیر بکە", "بدە بە", "بنێرە بۆ", "bişîne", "bişînî",
                               "parve bike", "rêke", "parve bikî", "bide", "بهنێرە", "فرێکە", "هنارتن", "کیانە پەی"]
    private static let show = ["پیشان بدە", "پیشانم بدە", "پیشان بدەیت", "پیشانم بدەیت", "نیشان بدە", "نیشانم بدە", "نیشانم بدەیت", "با ببینم", "ببینم",
                               "بیهێنە سەر شاشە", "بخوێنەوە", "بۆم بخوێنەوە", "بۆم بخوێنیتەوە", "دەربخە", "بۆم دەربخە", "بهێنە", "سەیری بکەم", "کوا", "کوان",
                               "بڵێ بزانم", "چیم نووسیوە", "بکەرەوە", "بۆم بکەرەوە", "nîşan bide", "nîşanî min bide", "nîşan bidî", "ka ez bibînim", "bixwîne",
                               "ji min re bixwîne", "binêrim", "bîne ser ekranê", "bibînim", "نیشا من بدە", "نیشان من بدە", "بخوینە", "نیشان بە", "نیشان دە"]
    private static let write = ["بنووسە", "بۆم بنووسە", "بنووسیت", "بینووسیت", "تۆمار بکە", "تۆماری بکە", "تۆمار بکەیت", "یاداشت بکە", "بینووسە", "هەڵیبگرە",
                                "لای خۆت بینووسە", "تۆمارێک بکە", "binivîse", "binivîsî", "tomar bike", "qeyd bike", "بنڤیسە", "بۆ من بنڤیسە", "تۆمار کە", "بنۊس",
                                "بنویسە"]
    private static let keep = ["پاشەکەوت بکە", "هەڵبگرە", "لەبیرت بێت", "hilîne", "بپارێزە", "هەلگرە"]
    private static let delete = ["بسڕەوە", "بۆم بسڕەوە", "بسڕیتەوە", "بیسڕیتەوە", "لایبە", "لاببە", "لایببەیت", "پاکی بکەرەوە", "فڕێی بدە", "ڕەشی بکەرەوە", "لابە",
                                 "دەریبکە", "فڕێ بدە", "نەیهێڵە", "مەهێڵە", "بیسڕەوە", "jê bibe", "jê bibî", "rake", "bavêje", "paqij bike", "ژێ ببە", "ڕاکە",
                                 "پاقژ بکە", "پاک بکە", "لاوەرە"]
    private static let bring = ["بهێنە", "بێنە", "بۆم بهێنە", "لەگەڵ خۆت بهێنە", "با بهێنێت", "بهێنێت", "بکڕە", "بۆم بکڕە", "بێنێ", "بهێنێ", "بۆم وەربگرە",
                                "وەربگرێ", "وەربگرە", "لەگەڵ خۆت بێنە", "bîne", "ji min re bîne", "bila bîne", "bikire", "bistîne", "بینە", "بلا بینیت", "بکڕیت",
                                "بارە"]
    private static let again = ["دووبارە", "جارێکی تر", "جارێکی دیکە", "دیسان", "سەرلەنوێ", "هەمدیسان", "dîsa", "careke din", "ji nû ve", "دیسا", "جارەکا دی",
                                "هەم", "وەرە دووبارە"]
    private static let when = ["کەی", "کەیە", "چ کاتێک", "چ کاتێکە", "چ وەختێک", "کەنگێ", "سەعات چەند", "سەعات چەندە", "لە چ سەعاتێک", "چەندی ماوە", "چ ڕۆژێکە",
                               "چ ڕۆژێک", "دەکەوێتە کەی", "kengî", "kengî ye", "kengê", "saet çend", "di saet çendan de", "çiqas maye", "کەنگی", "کەنگیە",
                               "سەعەت چەند", "چ وەخت"]
    private static let howMuch = ["چەند", "چەندە", "چەندێک", "çend", "çiqas", "چەندێ", "چەن"]
    private static let left = ["چەند ماوە", "چەندی ماوە", "چەندی تری ماوە", "چەند دەمێنێت", "ماوە", "çend maye", "çiqas maye", "çiqas ma", "çiqas dimîne",
                               "hîn pir heye", "چەند مایە", "چەن مەنیە", "چەن مەنەن", "زۆری ماوە", "کەمی ماوە", "چەند دەقەی ماوە"]
    /// «چەند ڕۆژ ماوە بۆ …» or «… کەیە».
    private static let leftOrWhen = ["چەند ماوە", "چەندی ماوە", "چەند ڕۆژ ماوە", "چەند ڕۆژی ماوە", "چەند دەمێنێت", "کەی", "کەیە", "چ کاتێک", "چ کاتێکە", "چ ڕۆژێک",
                                     "چ ڕۆژێکە", "کەی دێت", "دەکەوێتە کەی", "çend maye", "çiqas maye", "çend roj mane", "زۆری ماوە", "کەی دەست پێ دەکات",
                                     "دەبێتە کەی", "کەی دەبێت", "چەند ڕۆژی تر", "kengî", "kengî ye", "kengê", "kengî tê", "kîjan roj e", "hîn pir heye",
                                     "kengî dest pê dike", "چەند مایە", "چەند ڕۆژ ماینە", "کەنگی", "کەنگیە", "کەنگی دهێت", "چەن مەنیە", "چەن مەنەن"]
    private static let nearest = ["نزیکترین", "لە نزیکم", "لەم نزیکانە", "لێرە نزیک", "نزیکە", "لە کوێیە", "لە کوێ هەیە", "بۆم بدۆزەرەوە", "بدۆزەرەوە", "ڕێگای",
                                  "بمبە بۆ", "بۆم بدۆزەوە", "بدۆزەوە", "نزیک هەیە", "نزیکم", "هەیە لێرە", "لە کوێ", "پیشان بدە", "پیشانم بدە", "لەم دەوروبەرە",
                                  "کام نزیکە", "دەمەوێت بچم بۆ", "nêzîktirîn", "herî nêzîk", "li nêzîk", "li ku ye", "li ku heye", "ji min re bibîne", "min bibe",
                                  "nîşanî min bide", "li vir nêzîk", "li ku", "li van deran", "li vê derê", "heye", "نێزیکترین", "ل نێزیک", "ل کیرێیە",
                                  "ل کیرێ هەیە", "ها لە کوو"]
    private static let whereIs = ["لە کوێیە", "لە کوێ", "کوا", "کوانێ", "بدۆزەرەوە", "بۆم بدۆزەرەوە", "نایدۆزمەوە", "ون بووە", "دیار نییە", "بۆم بدۆزەوە",
                                  "بدۆزەوە", "لە کوێی", "li ku ye", "kanî", "bibîne", "winda bûye", "nabînim", "li ku", "nayê dîtin", "ل کیرێیە", "ببینە",
                                  "بەرزە بوویە", "کا"]

    private static let medicine = ["دەرمان", "دەوا", "حەب", "derman", "heb"]
    private static let myMedicine = ["min dermanê xwe", "من دەرمانێ خۆ"]
    private static let water = ["ئاو", "av", "ئاڤ"]
    private static let bread = ["نان", "سەموون", "nan"]
    private static let doctor = ["دکتۆر", "پزیشک", "حەکیم", "doktor", "bijîşk", "نۆژدار"]
    private static let prayer = ["بانگ", "نوێژ", "nimêj", "ezan", "نڤێژ", "ئەزان"]
    private static let photos = ["وێنە", "ڕەسم", "فۆتۆ", "عەکس", "وێنەکان", "wêne", "foto", "resim", "resmên", "ئەکس"]
    private static let today = ["ئەمڕۆ", "îro", "îroj", "ئەڤرۆ", "ئمڕوو", "ئارۆ"]
    private static let whatDay = ["چ ڕۆژێک", "چ ڕۆژێکە", "کام ڕۆژ", "çi roj", "چی ڕۆژ", "چی ڕۆژێکە", "چەند شەممەیە", "چ شەممەیەک", "چ ڕۆژا حەفتیێ", "kîjan roj",
                                  "dibe çi", "kîjan roja hefteyê", "چ ڕۆژە", "کیژ ڕۆژە"]
    private static let note = ["تێبینی", "تێبینییەکان", "یاداشت", "نۆت", "یادداشت", "نووسراوەکانم", "nîşe", "not", "nota min", "nota", "nivîsên min"]
    private static let list = ["لیست", "لیستە", "قایمە", "لیستی کڕین", "لیستی بازاڕ", "lîste", "lîsteya kirînê", "lîsteya bazarê", "lîsteya min"]
    private static let timer = ["تایمەر", "مونەبیه", "تایمەرەکەم", "taymer", "demjimêr", "tîmer"]
    private static let bloodPressure = ["پەستانی خوێن", "زەختی خوێن", "فشاری خوێن", "پەستان", "زەخت", "فشار", "tansiyon", "pestana xwînê", "zexta xwînê",
                                        "tansiyona min", "پەستانا خوینێ", "فشارا خوینێ"]
    private static let sugar = ["شەکرە", "شەکری خوێن", "şekir", "şekirê xwînê", "şekirê min", "قەند", "شەکرم", "شەکری خوێنم"]
    private static let mySaid = ["قسەکەم", "قسەکانم", "ئەوەی گوتم", "ئەوەی وتم", "نووسینەکە", "دەقەکە", "gotina min", "tiştê min got", "nivîs",
                                 "گۆتنا من", "ئاخفتنا من"]
    private static let screen = ["شاشە", "باکگراوند", "moda", "سکرین", "ekran", "şaşe"]
    private static let youTube = ["یوتیوب", "youtube"]
    private static let search = ["بگەڕێ", "بۆم بگەڕێ", "سێرچ بکە", "bigere", "lê bigere", "لێ بگەڕە"]

    // MARK: 5–10, 56–65 messages

    /// The rest says who it goes to: «بە کوڕەکەم بڵێ من باشم».
    private static func message(_ id: VoiceCommandID, _ title: String, _ said: [String]...) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [tell] + said, takesRest: true, careful: true, may: messageWords, unless: otherWriting)
    }

    private static let messageWords = ["نامە", "نامەیەک", "پەیام", "پەیامێک", "مەسج", "مەسجێک", "بە نامە", "من", "ئێستا", "ئەمڕۆ", "peyam", "mesaj", "ez"]
    /// «تێبینی بنووسە نان بکڕە» is a note, not a message.
    private static let otherWriting = note + list + debt + spending

    /// A question can be asked or said.
    private static let ask = ["بپرسە", "لێی بپرسە", "بزانە", "پرسیار بکە", "bipirse", "jê bipirse", "پسیار بکە", "پەرسە"] + tell

    private static let messages: [CommandSpec] = [
        message(.sendFine, "بڵێ من باشم",
                ["من باشم", "من چاکم", "باشم خەمت نەبێ", "rewşa min baş e", "باشم", "چاکم", "حاڵم باشە", "زۆر باشم", "هیچم نییە", "خەمت نەبێت من باشم", "سەلامەتم", "ez baş im merak neke", "ez sax im", "ez baş im", "ئەز باشم", "خاسم", "خاسەنا"]),
        message(.sendCallMe, "بڵێ با پەیوەندیم پێوە بکات",
                ["پەیوەندیم پێوە بکات", "تەلەفۆنم بۆ بکە", "پەیوەندیم پێوە بکە", "زەنگم بۆ لێ بدە", "تەلەفۆنێکم بۆ بکە", "با پەیوەندیم پێوە بکات", "تەلەفۆنم بۆ بکات", "زەنگم بۆ لێ بدات", "زەنگم لێ بدات",
                 "telefonî min bike", "bila telefonî min bike", "li min bigere", "تەلەفۆنێ بۆ من بکە", "تەلەفۆنا من بکە"]),
        message(.sendOnMyWay, "بڵێ وا لە ڕێگام",
                ["لە ڕێگام", "لە ڕێدام", "ez bi rê ketim", "وا لە ڕێگام", "بەڕێوەم", "وا دێم", "خەریکم دێم", "ئەوە هاتم", "لە ڕێم", "بەم زووانە دەگەم", "ez di rê me", "va ez têm", "ez di rê de me", "ez têm", "ئەز ل ڕێکێمە", "ئەز یێ دهێم"]),
        // Asking needs its own verbs, so it doesn't use `tell` alone.
        CommandSpec(id: .sendWhereAreYou, title: "بپرسە لە کوێی",
                    slots: [["بپرسە", "لێی بپرسە", "پرسیار بکە", "بڵێ", "بنووسە", "بزانە", "binivîse", "بنێرە", "bipirse", "jê bipirse", "bêje", "bişîne", "پسیار بکە", "بێژە", "بۊش", "پەرسە", "واچە"],
                            ["لە کوێی", "لە کوێیت", "لە کوێیە", "تۆ لە کوێیت", "ئێستا لە کوێی", "گەیشتیتە کوێ", "لە کوێ ماویت", "niha tu li ku yî", "tu li ku yî", "tu li ku derê yî", "تو ل کیرێی"]],
                    takesRest: true, careful: true),
        message(.sendNeedYou, "بڵێ پێویستم پێتە",
                ["پێویستم پێتە", "موحتاجی تۆم", "موحتاجتم", "tu ji min re lazim î", "پێویستم بە تۆیە", "ئیشم پێتە", "کارم پێتە", "ئیشێکم پێتە", "پێویستم بە یارمەتیتە", "karê min bi te heye", "pêwîstiya min bi te heye", "hewcedariya min bi te heye",
                 "ez hewceyî te me", "ئەز پێدڤی تەمە", "من تو پێدڤی"]),
        CommandSpec(id: .sendLocation, title: "شوێنەکەم بنێرە",
                    slots: [["شوێنەکەم", "شوێنی من", "شوێنی خۆم", "شوێنم", "جێگاکەم", "لە کوێم", "لۆکەیشن", "لۆکەیشنم", "لۆکەیشنەکەم", "شوێنی ئێستام", "ez li ku me", "cihê min", "lokasyon", "جهێ من", "یاگێم"], send + ["کیانە"]],
                    takesRest: true, careful: true),
        message(.sendGoodMorning, "بڵێ بەیانیت باش", ["بەیانیت باش", "sibe xêr", "سڵاوی بەیانی", "سڵاوی بەیانیان", "بەیانی باش", "beyanî baş", "sibe baş", "sibeha te bi xêr", "سپێدە باش"]),
        message(.sendGoodNight, "بڵێ شەوت باش", ["شەوت باش", "şevxweş", "شەو باش", "شەوت شاد", "شەو شاد", "şev baş", "şeva te xweş", "شەڤ باش"]),
        message(.sendThanks, "بڵێ سوپاس", ["سوپاس", "سوپاسی بکە", "زۆر سوپاس", "سوپاست دەکەم", "دەستت خۆش بێت", "دەستخۆش", "مەمنوونم", "خوا ڕازی بێت", "destê te sax be", "spas", "gelek spas", "سپاس", "دەستێ تە خۆش"]),
        message(.sendArrived, "بڵێ گەیشتم", ["گەیشتم", "bi silametî gihîştim", "گەیشتووم", "بە سەلامەتی گەیشتمە جێ", "گەیشتمە جێ", "بە سەلامەتی گەیشتم", "گەیشتمەوە", "گەیشتمەوە ماڵ", "ez hatim", "ez gihîştim malê", "ez gihîştim", "gihîştim", "ئەز گەهشتم", "ڕەسیم"]),
        message(.sendLate, "بڵێ دوا دەکەوم", ["دوا دەکەوم", "تۆزێک دوا دەکەوم", "چاوەڕێ بێت", "دوا کەوتم", "درەنگ دێم", "درەنگ دەگەم", "کەمێک دوا دەکەوم", "چاوەڕێم مەکە درەنگ دێم", "تۆزێک درەنگم", "ez dereng dimînim", "ez dereng mam", "ez ê dereng werim",
                                              "dereng têm", "ئەز گیرۆ بووم", "ئەز درەنگ دهێم"]),
        message(.sendDinner, "بڵێ وەرە بۆ نانی ئێوارە", ["وەرە", "بانگ بکە", "vexwîne", "با بێت", "were", "werin", "bila were"],
                ["نانی ئێوارە", "ser şîvê", "بۆ نانی ئێوارە", "نانی شەو", "شێو", "şîv", "ji bo şîvê", "xwarina êvarê", "شیڤ", "شام"]),
        message(.sendBread, "بڵێ نان بهێنە", bread, bring),
        message(.sendBringMedicine, "بڵێ دەرمانەکەم بهێنە", medicine, bring),
        message(.sendAtDoctor, "بڵێ لای دکتۆرم",
                ["لای دکتۆرم", "لای دکتۆرەکەم", "لە عەیادەم", "لە نەخۆشخانەم", "لە لای دکتۆرم", "لای پزیشکم", "لای حەکیمم", "li cem doktor im", "li cem bijîşk im", "li ba doktor im",
                 "ل دەڤ دکتۆریمە", "ل جەم نۆژداریمە"]),
        message(.sendUnwell, "بڵێ باش نیم",
                ["باش نیم", "تێکچووم", "حاڵم خراپە", "چاک نیم", "حاڵم باش نییە", "نەخۆشم", "ناساغم", "ez ne baş im", "ez nexweş im", "ئەز نە باشم", "ئەز نەساخم", "خاس نیم", "خاس نیەنا"]),
        CommandSpec(id: .sendHowAreYou, title: "بڵێ چۆنی",
                    slots: [ask, ["چۆنی", "çawan î", "چۆنیت", "حاڵت چۆنە", "ئەحواڵت چۆنە", "باشی", "باشیت", "چاکی", "tu çawa yî", "çawa yî", "tu baş î", "halê te çawa ye",
                                  "تو چەوانی", "چەوانی", "چۊنی", "خاسی", "چەنی"]],
                    takesRest: true, careful: true, may: messageWords, unless: otherWriting),
        CommandSpec(id: .sendWhenComing, title: "بپرسە کەی دێیت",
                    slots: [ask, ["کەی دێیت", "tu yê kengî bêyî", "saet çendan têyî", "کەی دێیتەوە", "کەی دەگەیت", "کەی دەگەیتەوە", "کەی دێیتە ماڵەوە", "سەعات چەند دێیت", "سەعات چەند دێی", "kengî têyî", "tu kengî têyî",
                                  "kengê têyî", "kengî vedigerî", "کەنگی دهێی", "کەنگی دزڤڕی", "کەی تیەیت"]],
                    takesRest: true, careful: true, may: messageWords, unless: otherWriting),
        message(.sendComeHere, "بڵێ وەرە بۆ لام",
                ["وەرە بۆ لام", "وەرە لام", "li cem min", "سەرێکم لێ بدە", "وەرە ئێرە", "وەرە بۆ ئێرە", "با بێتە لام", "با بێت بۆ لام", "سەرم لێ بدە", "were cem min", "were ba min", "were vir",
                 "bila were cem min", "وەرە دەڤ من", "وەرە جەم من", "وەرە ڤێرە", "بیاو لام"]),
        message(.sendMissYou, "بڵێ بیرت دەکەم",
                ["بیرت دەکەم", "dilê min teng bûye", "غەریبیت دەکەم", "غەریبیت ئەکەم", "زۆر بیرت دەکەم", "بیرت ئەکەم", "بیری دەکەم", "بیرم کردوویت", "min bêriya te kiriye", "bêriya te dikim", "bêriya wî dikim",
                 "من بێریا تە کریە", "بیریا تە دکەم", "هۆرت کەم"]),
        message(.sendHappyEid, "بڵێ جەژنت پیرۆز بێت",
                ["جەژنت پیرۆز بێت", "جەژنت پیرۆز", "جەژنی پیرۆز", "جەژنە پیرۆزە", "پیرۆزبایی جەژن", "cejna te pîroz be", "cejna we pîroz be", "eyda te pîroz be", "جەژنا تە پیرۆز بیت",
                 "جەژنا هەوە پیرۆز بیت", "جەژنت مبارەک بوو"]),
        message(.sendHappyNewroz, "بڵێ نەورۆزت پیرۆز بێت",
                ["نەورۆزت پیرۆز بێت", "نەورۆزت پیرۆز", "نەورۆزتان پیرۆز بێت", "پیرۆزبایی نەورۆز", "newroza te pîroz be", "newroza we pîroz be", "نەورۆزا تە پیرۆز بیت", "نەورۆزت مبارەک بوو"]),
        message(.sendHappyBirthday, "بڵێ لەدایکبوونت پیرۆز بێت",
                ["لەدایکبوونت پیرۆز بێت", "ڕۆژی لەدایکبوونت پیرۆز بێت", "لەدایکبوونت پیرۆز", "roja jidayikbûna te pîroz be", "تەمەندرێژ بیت", "ساڵیادت پیرۆز بێت", "پیرۆزبایی لەدایکبوون", "rojbûna te pîroz be",
                 "rojbûna te pîroz", "ڕۆژا ژدایکبوونا تە پیرۆز بیت", "ژدایکبوونا تە پیرۆز بیت"]),
        message(.sendCondolence, "بڵێ سەرەخۆشیت لێ دەکەم",
                ["سەرەخۆشی", "xwedê rehma xwe lê bike", "پرسە و سەرەخۆشی", "سەرەخۆشیم", "سەرەخۆشیت لێ دەکەم", "سەرت خۆش بێت", "خوا لێی خۆش بێت", "serê te sax be", "serê we sax be", "sersaxî", "سەرێ تە ساخ بیت",
                 "سەرێ هەوە ساخ بیت", "سەرساخی"]),
        message(.sendGetWell, "بڵێ زوو چاک ببیتەوە",
                ["زوو چاک ببیتەوە", "xwedê şifayê bide te", "خوا شیفات بدات", "بەڵات دوور بێت", "زوو هەستیتەوە", "چاک ببیتەوە", "هیوادارم چاک ببیتەوە", "شیفات بۆ بێت", "بەخێر چاک بیتەوە", "derbasbûyî be", "zû baş bibe", "bi xêr baş bibî",
                 "دەرباسبووی بیت", "زوی باش ببە"]),
        message(.sendAtHome, "بڵێ لە ماڵەوەم",
                ["لە ماڵەوەم", "li mala xwe me", "لە ماڵەوە دانیشتووم", "لە ماڵم", "من لە ماڵەوەم", "ماڵەوەم", "ez li malê me", "li malê me", "ez li mal im", "ئەز ل مالێمە", "ئەز ل مالم", "ها لە ماڵم", "یانەنا"]),
        message(.sendCantTalk, "بڵێ ئێستا ناتوانم قسە بکەم",
                ["ناتوانم قسە بکەم", "nikarim bersiva telefonê bidim", "ناتوانم وەڵامی تەلەفۆن بدەمەوە", "ئێستا ناتوانم قسە بکەم", "ناتوانم وەڵام بدەمەوە", "سەرم قاڵە", "ez nikarim biaxivim", "niha nikarim biaxivim", "ez mijûl im",
                 "ئەز نەشێم باخڤم", "ئەز مژویلم"]),
        message(.sendCallLater, "بڵێ دواتر تەلەفۆنت بۆ دەکەم",
                ["دواتر تەلەفۆنت بۆ دەکەم", "paşê li te digerim", "paşê telefonî te dikim", "پاشان پەیوەندیت پێوە دەکەم", "دوایی پەیوەندیت پێوە دەکەم", "پاشان تەلەفۆنت بۆ دەکەم", "دواتر پەیوەندیت پێوە دەکەم", "دوایی تەلەفۆنت بۆ دەکەم", "دواتر زەنگت بۆ لێ دەدەم", "کەمێکی تر تەلەفۆنت بۆ دەکەم",
                 "ez ê paşê telefonî te bikim", "paşê telefon dikim", "ez ê paşê li te bigerim", "پاشی دێ تەلەفۆنێ تە کەم", "پاشی تەلەفۆن دکەم"]),
        message(.sendPickMeUp, "بڵێ وەرە بەدوامدا",
                ["وەرە بەدوامدا", "وەرە بمبەرەوە", "وەرە بەدوامەوە", "وەرە شوێنم", "بێ بەدوامدا", "بمبەرەوە ماڵەوە", "وەرە بمبە", "were min bibe", "were pey min", "were min hilde",
                 "وەرە من ببە", "وەرە ل دویڤ من"]),
        message(.sendWater, "بڵێ ئاو بهێنە", water, bring),
    ]

    // MARK: 11–13 calls and photos

    private static let family: [CommandSpec] = [
        CommandSpec(id: .callAgain, title: "دووبارە پەیوەندی بکەرەوە",
                    slots: [again + ["ئەوەی پێشوو", "کەسی پێشوو", "دوا کەس", "heman kes"], ["پەیوەندی بکەرەوە", "پەیوەندی بکە", "تەلەفۆن بکەوە", "زەنگی بۆ لێ بدەرەوە", "پەیوەندی پێوە بکەرەوە", "پەیوەندی بکەیتەوە", "هەمان کەس", "تەلەفۆن بکەرەوە", "telefonî wî bike", "تەلەفۆن بکە", "زەنگ لێ بدەرەوە", "زەنگ لێ بدە",
                                    "telefon bike", "bang bike", "lê bigere", "تەلەفۆن ڤەکە", "گازی بکە"]],
                    careful: true),
        CommandSpec(id: .videoCall, title: "پەیوەندی ڤیدیۆیی بکە",
                    slots: [["ڤیدیۆ", "وێنەدار", "ڤیدیۆیی", "بە ڤیدیۆ", "vîdyo", "bi vîdyoyê"],
                            ["پەیوەندی", "تەلەفۆن", "تەلەفۆنی", "ببینم", "bibînim", "پەیوەندی بکە", "تەلەفۆن بکە", "قسە بکەم", "telefon bike", "bang bike", "گازی بکە"]],
                    takesRest: true, careful: true),
        CommandSpec(id: .familyPhotos, title: "وێنەی خێزانەکەم پیشان بدە",
                    slots: [photos, ["خێزان", "ماڵ و منداڵ", "منداڵەکانم", "منداڵەکان", "نەوەکانم", "کوڕ و کچەکانم", "خزمەکانم", "neviyên min", "کەسوکارم", "بنەماڵە", "malbat", "zarokên min", "زارۆکێن من", "خانەوادە"], show]),
    ]

    // MARK: 14, 15, 66–72 medicine and health

    private static let health: [CommandSpec] = [[
        // «خوارد» (took) and «خواردووە» (have I taken?) differ by an ending only: the closest pair in this list.
        CommandSpec(id: .tookMedicine, title: "دەرمانەکەم خوارد",
                    slots: [medicine + myMedicine, ["خوارد", "ئێستا خواردم", "خواردم", "قووتم دا", "وەرمگرت", "min xwar", "vexwar", "xwar", "خوار", "وارد"]],
                    careful: true, unless: ["ma", "gelo", "ئایا", "ئەرێ", "ئەرێ من"]),  // one ending away from the question below: a misheard question must not log a dose
        CommandSpec(id: .didTakeMedicine, title: "دەرمانم خواردووە؟",
                    slots: [medicine + myMedicine + ["ئایا دەرمانم", "ئایا دەرمانەکەم", "ma min dermanê xwe", "gelo min dermanê xwe", "ئەرێ من دەرمانێ خۆ"],
                            ["خواردووە", "خواردوومە", "xwariye", "خواریە"]]),
        CommandSpec(id: .writePressure, title: "پەستانی خوێنم بنووسە", slots: [bloodPressure, write], takesRest: true),
        CommandSpec(id: .showPressure, title: "پەستانی خوێنم پیشان بدە", slots: [bloodPressure, show + ["چەند بوو", "چەندە", "چەند بووە", "بووە", "çend bû", "çend e"]], may: ["ژمارەکانی", "تۆماری", "تۆمارێن", "پێشتر", "ئەم ڕۆژانە", "چەند", "tomarên"]),
        CommandSpec(id: .writeSugar, title: "شەکرەکەم بنووسە", slots: [sugar, write], takesRest: true),
        CommandSpec(id: .showSugar, title: "شەکرەکەم پیشان بدە", slots: [sugar, show + ["چەند بوو", "چەندە", "چەند بووە", "بووە", "çend bû", "çend e"]], may: ["ژمارەکانی", "تۆماری", "تۆمارێن", "پێشتر", "ئەم ڕۆژانە", "چەند", "tomarên"]),
        CommandSpec(id: .drankWater, title: "ئاوم خواردەوە",
                    slots: [water, ["خواردەوە", "خواردمەوە", "پەرداخێکم خواردەوە", "نۆشی", "نۆشم کرد", "vexwar", "min vexwar", "ڤەخوار", "خواردم", "وارد"]]),
        CommandSpec(id: .waterToday, title: "چەند ئاوم خواردووەتەوە؟",
                    slots: [howMuch, water, ["خواردووەتەوە", "خواردۆتەوە", "خواردەوە", "vexwar", "vexwariye", "ڤەخوار", "ڤەخواریە", "خواردمە"]]),
        ],
        logged(.writeWeight, .showWeight, "کێشم", ["کێشم", "کێش", "kîloya min", "کێشی من", "وەزنم", "وەزن", "قورساییم", "kêşa min", "giraniya min", "kêş", "کێشا من", "گرانیا من"]),
        logged(.writeTemperature, .showTemperature, "پلەی گەرمیم",
               ["پلەی گەرمیم", "گەرمیم", "گەرمی لەشم", "تام", "پلەی تام", "germahiya min", "taya min", "germahî", "گەرماتیا من", "گەرماتی", "تاوم"]),
        logged(.writePain, .showPain, "ئازارەکەم",
               ["ئازارەکەم", "ئازارەکانم", "ئازار", "ئێشم", "ئێشەکەم", "ژانم", "êşa min", "êşên min", "êş", "ئێشا من", "ئێشێن من", "ژانەکەم"]),
        logged(.writeSleep, .showSleep, "خەوم", ["خەوم", "خەوی من", "نووستم", "خەوتووم", "raketim", "razam", "نووستنم", "کاتی خەوم", "xewa min", "raketina min", "xew", "خەوا من", "نڤستنا من"]),
        logged(.writeSteps, .showSteps, "هەنگاوەکانم",
               ["هەنگاوەکانم", "هەنگاوم", "هەنگاو", "gavan", "ڕۆیشتنم", "پیاسەم", "پیاسەکەم", "gavên min", "gav", "meşa min", "پێنگاڤێن من", "پێنگاڤ", "قەدەمەکانم"]),
        logged(.writePulse, .showPulse, "لێدانی دڵم",
               ["لێدانی دڵم", "لێدانی دڵ", "دڵم لێدان", "نەبزم", "نەبز", "lêdana dilê min", "lêdana dil", "nebza min", "لێدانا دلێ من", "تەپشی دڵم"]),
        logged(.writeDoctorQuestion, .showDoctorQuestions, "پرسیارێک بۆ دکتۆر", show: "پرسیارەکانی دکتۆر",
               ["پرسیارێک بۆ دکتۆر", "پرسیار بۆ دکتۆر", "پرسیارەکانی دکتۆر", "پرسیارەکانم بۆ دکتۆر", "پرسیاری دکتۆر", "پرسیارێک بۆ پزیشک", "pirsekê ji bo doktor", "pirsên ji bo doktor",
                "pirsên doktor", "پسیارەکێ بۆ دکتۆری", "پسیارێن دکتۆری"]),
        logged(.writeBloodGroup, .showBloodGroup, "گرووپی خوێنم",
               ["گرووپی خوێنم", "خوێنم گرووپی", "فەسیلەی خوێن", "گرووپی خوێن", "جۆری خوێنم", "فەسیلەی خوێنم", "koma xwîna min", "grûpa xwîna min", "گرووپا خوینا من", "جۆرێ خوینا من", "گروو خوێنم"]),
        [CommandSpec(id: .healthSummary, title: "تۆمارەکانی تەندروستیم پیشان بدە", slots: [healthNotes, show], unless: ["bişîne", "بنێرە"]),
         CommandSpec(id: .shareHealth, title: "تۆمارەکانی تەندروستیم بنێرە", slots: [healthNotes, send + ["بۆ دکتۆر بنێرە", "پیشانی دکتۆر بدە"]], careful: true)],
        [CommandSpec(id: .doctorVisit, title: "کەی دکتۆرم هەیە؟",
                    slots: [["دکتۆرم هەیە", "دکتۆر", "سەردانی دکتۆر", "پزیشک", "حەکیم", "doktorê min", "bijîşkê min", "randevuya min", "doktor", "نۆژدار"], when])],
    ].flatMap { $0 }

    private static let healthNotes = ["تۆمارەکانی تەندروستیم", "تۆماری تەندروستی", "تێبینییەکانی تەندروستی", "تەندروستیم", "تەندروستی", "باری تەندروستیم",
                                      "تێبینییە تەندروستییەکانم", "دۆسیەی تەندروستیم", "tomarên tenduristiya min", "tenduristiya min", "tenduristî",
                                      "notên tenduristiya min", "تۆمارێن ساخلەمیا من", "ساخلەمیا من", "سلامەتیم"]

    private static let notHealth = ["لەدایکبوون", "لەدایکبوونی", "rojbûna", "ژدایکبوونا", "ئازاد", "سوپاس", "پیرۆز", "خەرجی", "قەرز", "شەکرە"]

    /// A health note has two commands: write it down, and show what was written.
    private static func logged(_ write: VoiceCommandID, _ show: VoiceCommandID, _ name: String, show plural: String? = nil, _ said: [String]) -> [CommandSpec] {
        [CommandSpec(id: write, title: "\(name) بنووسە", slots: [said, Self.write], takesRest: true, unless: notHealth),
         CommandSpec(id: show, title: "\(plural ?? name) پیشان بدە", slots: [said, Self.show + ["چەند بوو", "چەندە", "چییە", "چی بوو", "çend bû", "çend e", "çi ye", "çi bû", "چەند بووە", "بووە", "چەند بوویە", "چیە"]],
                     may: ["تۆمارەکانی", "تۆماری", "ژمارەکانی", "لیستی", "پێشوو", "پێشتر", "ئەم هەفتەیە", "ئەم ڕۆژانە", "ئەمڕۆ", "پێم بڵێ", "tomarên", "تۆمارێن", "چەند", "چەندە"])]
    }

    // MARK: 4, 16–19, 81 timers and alarms

    private static let timers: [CommandSpec] = [
        CommandSpec(id: .setTimer, title: "تایمەر دابنێ",
                    slots: [timer, ["دابنێ", "بگرە", "بۆم دابنێ", "دابنێیت", "دەست پێ بکە", "بخەرە سەر", "هەڵکە", "ڕێک بخە", "destpê bike", "deynî", "deyne", "saz bike", "دانە", "بنە", "بنیە"]], takesRest: true, unless: ["دەقەی تر", "خولەکی تر", "دەقیقەی تر", "زیاد بکە", "درێژتر بکە"]),
        CommandSpec(id: .wakeMe, title: "هەڵمبستێنە",
                    slots: [["هەڵمبستێنە", "هەڵمبستێنیت", "هەڵمسێنە", "لە خەو هەڵمبستێنە", "بەخەبەرم بهێنە", "زەنگم بۆ دابنێ", "هەڵمبستێنەوە", "alarmê deyne", "min hişyar bikî", "خەبەرم بکەرەوە", "بێدارم بکەرەوە",
                             "min hişyar bike", "min şiyar bike", "min ji xew rake", "من هشیار بکە", "من ژ خەو ڕاکە"]],
                    takesRest: true, unless: ["کەی", "kengî", "کەنگی", "پێویست ناکات", "ne hewce ye"]),
        CommandSpec(id: .stopTimer, title: "تایمەرەکە بوەستێنە",
                    slots: [timer, ["بوەستێنە", "بیوەستێنە", "بوەستێنیت", "ڕایبگرە", "بیبڕە", "بیکوژێنەوە", "ناوێ", "betal bike", "بەسە", "تەواوی بکە", "لای ببە", "بێدەنگی بکە", "bide sekinandin", "vemirîne", "rawestîne", "bisekinîne", "ڕاوەستینە"]]),
        // Nothing but "how much is left?": with any other subject another command explains more of the sentence.
        CommandSpec(id: .timeLeft, title: "چەندی ماوە؟",
                    slots: [left + ["چەند دەقەی تری ماوە", "تایمەر کەی تەواو دەبێت", "کاتی تایمەر کەی تەواو دەبێ", "کەی تەواو دەبێت", "kengî biqede", "چەند خولەکی ماوە", "چەند دەقیقەی ماوە", "تایمەرەکە چەندی ماوە", "çend deqe mane", "چەند دەقە ماینە"]], unless: ["سحوور", "پارشێو", "بەربانگ", "ڕۆژوو"]),
        CommandSpec(id: .today, title: "ئەمڕۆ چیم هەیە؟",
                    slots: [today, ["چیم هەیە", "ئیشی", "کاری", "چی هەیە", "چ کارێکم هەیە", "چی بکەم", "دەبێت چی بکەم", "کارەکانم", "چییە ئیشم", "ئیشی ئەمڕۆم چییە", "بەرنامەی", "بەرنامەم پێ بڵێ", "بەرنامەم چییە", "divê ez çi bikim", "ئیشم چییە", "çi heye", "çi karê min heye", "من چ هەیە", "چە دێرم", "چێشم هەن"]], may: ["چییە", "پێم بڵێ", "پێ بڵێ", "بۆم"]),
        CommandSpec(id: .stopwatch, title: "کات بژمێرە",
                    slots: [["کات", "کاتژمێر", "ساعەتی وەستان", "ستۆپوۆچ", "سەعات", "وەخت", "dem", "wext", "saet", "دەم"],
                            ["بژمێرە", "دەست پێ بکە", "بکەوە", "حساب بکە", "بپێوە", "bijmêre", "hesab bike", "بهژمێرە"]]),
        CommandSpec(id: .extendTimer, title: "٥ خولەک زیاد بکە بۆ تایمەرەکە",
                    slots: [timer, ["زیاد بکە", "خولەکی تر", "تر بخە سەر", "تر زیاد بکە", "تریشم بۆ زیاد بکە", "دەقەی تر", "زیاتر بکە", "درێژ بکەرەوە", "درێژتر بکە", "بۆ زیاد بکە", "zêde bike", "lê zêde bike", "dirêj bike", "زێدە بکە", "درێژ بکە", "زیای بکە"]],
                    takesRest: true),
        CommandSpec(id: .showWake, title: "زەنگی هەستانم بۆ کەیە؟", slots: [wakeAlarm + ["هەڵمدەستێنیت", "min hişyar bikî", "من هشیار کەی"], when + show + ["هەیە", "دانراوە", "heye", "هەس"]]),
        CommandSpec(id: .cancelWake, title: "زەنگی هەستان لابە",
                    slots: [wakeAlarm, delete + ["پێویست ناکات", "ناوێ", "بیکوژێنەوە", "بکوژێنەوە", "بوەستێنە", "هەڵیبوەشێنەوە", "با لێ نەدات", "vemirîne", "rawestîne", "betal bike", "ڤەمرینە"]], careful: true),
    ]

    private static let wakeAlarm = ["خەبەرم بکەیتەوە", "زەنگی هەستان", "زەنگی هەستانم", "زەنگی بەیانی", "ئەلارم", "ئەلارمی بەیانی", "کاتی هەستانم", "مونەبیهەکەم", "مونەبیه", "alarm",
                                    "alarma min", "alarma şiyarbûnê", "زەنگا ڕابوونێ", "ئالارم"]

    // MARK: sums, units and money

    private static let makes = ["چەندە", "چەند", "دەکاتە چەند", "چەند دەکات", "بکە بە", "بگۆڕە بۆ", "حساب بکە", "çend", "çend e", "dike çend", "bike", "hesab bike", "چەند دکەت", "چەنە"]

    private static func units(_ id: VoiceCommandID, _ title: String, _ one: [String], _ other: [String]) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [one, other], takesRest: true)
    }

    private static let discount = ["داشکاندن", "داشکان", "تەنزیلات", "تەخفیز", "daxistin", "daşikandin", "erzanî", "îndîrîm"]

    private static let sums: [CommandSpec] = [
        CommandSpec(id: .percent, title: "لە سەدا چەند دەکات؟",
                    slots: [["لە سەدا", "لە سەدی", "پێرسێنت", "لەسەدی", "ji sedî", "ژ سەدێ", "ژ سەدی", "دەرسەد"], makes], takesRest: true,
                    unless: discount + ["دۆلار", "یۆرۆ", "dolar", "ewro", "فەهرەنهایت", "کەسین"]),
        CommandSpec(id: .discount, title: "بە داشکاندنەوە چەندە؟",
                    slots: [["داشکاندن", "داشکاندنەوە", "داشکان", "تەخفیز", "هەرزانکردن", "daxistin", "daşikandin", "erzankirin", "erzanî", "îndîrîm", "تەنزیلات", "تەخفیف"], makes + ["بدەم", "bidim"]], takesRest: true),
        CommandSpec(id: .split, title: "پارەکە بەسەر کەسەکاندا دابەش بکە",
                    slots: [["کەس", "کەسین", "کەسەکاندا", "کەسدا", "منداڵ", "برا", "بەش", "kes", "kesan", "zarok", "کەسان", "نەفەر"],
                            ["دابەش بکە", "دابەشی بکە", "دابەش بکەیت", "بەش بکە", "بەسەر", "بەشی هەریەکەمان", "بەشی هەریەکە", "para her yekî", "parve bike", "belav bike", "par bike", "پشک بکە", "بەشەو بکە"]], takesRest: true),
        CommandSpec(id: .zakat, title: "زەکاتەکەم چەندە؟",
                    slots: [["زەکات", "زەکاتی", "زەکاتی ماڵ", "zekat", "zekata", "زەکاتا"], makes + ["دەبێت بدەم", "بدەم", "bidim", "دکەڤیتە من"]], takesRest: true),
        units(.miles, "میل چەند کیلۆمەترە؟", ["میل", "میلە", "mîl", "mil"], ["کیلۆمەتر", "کیلۆ مەتر", "kîlometre", "km", "کیلومیتر"]),
        units(.pounds, "پاوند چەند کیلۆیە؟", ["پاوند", "پاوەند", "ڕەتڵ", "pawnd", "pound"], ["کیلۆ", "کیلۆیە", "کیلۆگرام", "kîlo", "kg"]),
        units(.fahrenheit, "فەهرەنهایت چەند سیلیزییە؟", ["فەهرەنهایت", "فارنهایت", "فەهرەنهایتی", "fahrenheit", "fehrenhayt"],
              ["سیلیزی", "سیلیزیۆس", "سەنتیگراد", "پلەیە", "پلە", "celsius", "santîgrad", "pile", "سانتیگراد"]),
        units(.mithqal, "مسقاڵ چەند گرامە؟", ["مسقاڵ", "مسقال", "misqal", "مثقاڵ"], ["گرام", "گرامە", "gram", "گەرەم"]),
        units(.donum, "دۆنم چەند مەترە؟", ["دۆنم", "دۆنمە", "donim", "دونم"], ["مەتر", "مەترە", "مەتری چوارگۆشە", "مەتر دووجا", "metre", "metreçargoşe", "میتر"]),
        CommandSpec(id: .euros, title: "یۆرۆ بکە بە دینار", slots: [["یۆرۆ", "euro", "ewro", "ئیرۆ"], dinars], takesRest: true),
        CommandSpec(id: .dollars, title: "دۆلار بکە بە دینار", slots: [["دۆلار", "dolar"], dinars], takesRest: true),
    ]

    private static let dinars = ["دینار", "بە دینار", "بکە بە دینار", "چەندە", "دەکاتە چەند", "بگۆڕە بۆ دینار", "dînar", "bike dînar", "çend dînar e", "çiqas e", "چەند دینارە", "چەنە"]

    // MARK: 20–26, 73–80 prayer, dates and time

    private static let monthNames = ["کانوونی دووەم", "شوبات", "ئازار", "نیسان", "ئایار", "حوزەیران", "تەممووز", "ئاب", "ئەیلوول", "تشرینی یەکەم", "تشرینی دووەم", "کانوونی یەکەم",
                                     "çile", "sibat", "adar", "nîsan", "gulan", "hezîran", "tîrmeh", "tebax", "îlon", "cotmeh", "mijdar", "berfanbar"]

    private static func holy(_ id: VoiceCommandID, _ title: String, _ name: [String], unless: [String] = []) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [name, leftOrWhen], may: ["ڕۆژی", "ئەمساڵ", "داهاتوو", "îsal"], unless: unless)
    }

    private static let dates: [CommandSpec] = [
        CommandSpec(id: .nextPrayer, title: "بانگی داهاتوو کەیە؟",
                    slots: [prayer, ["داهاتوو", "داهاتوو کەیە", "دواتر", "دواتر سەعات چەندە", "داهاتوو سەعات چەندە", "دواتر کەیە", "ئەوەی دێت", "نزیک کەیە", "کام بانگە ئێستا", "bê kîjan e", "bê kengî ye", "a bê", "din kengî ye", "یا بهێت", "یا بهێت کەنگیە"]]),
        CommandSpec(id: .untilPrayer, title: "چەند ماوە بۆ بانگ؟", slots: [prayer, left]),
        CommandSpec(id: .qibla, title: "قیبلە لە کوێیە؟",
                    slots: [["قیبلە", "ڕووم بکەمە کوێ بۆ نوێژ", "ڕووم بکەم بۆ نوێژ", "berê xwe bidim", "ڕووگە", "qible"],
                            ["لە کوێیە", "بە کام لادایە", "کام لادایە", "لە کوێ", "لە کام لایە", "بەرەو کوێیە", "کام لایە", "ڕووم لە کوێ بکەم", "پیشانم بدە", "پیشان بدە", "بدۆزەرەوە", "li ku ye", "li kîjan alî ye", "nîşan bide", "ل کیرێیە", "ل کیژ لایە"]]),
        CommandSpec(id: .tomorrow, title: "سبەی چ ڕۆژێکە؟", slots: [["سبەی", "سبەینێ", "sibê", "sibe", "سوبەهی", "سەوای"], whatDay]),
        CommandSpec(id: .untilNewroz, title: "چەند ماوە بۆ نەورۆز؟", slots: [["نەورۆز", "newroz"], leftOrWhen]),
        CommandSpec(id: .ramadan, title: "ڕەمەزان کەیە؟", slots: [["ڕەمەزان", "مانگی ڕۆژوو", "remezan", "meha rojiyê", "هەیڤا ڕۆژیا"], leftOrWhen]),
        CommandSpec(id: .eid, title: "جەژن کەیە؟", slots: [["جەژن", "cejn", "eyd", "جەژنێ", "عەید"], leftOrWhen]),
        CommandSpec(id: .yesterday, title: "دوێنێ چ ڕۆژێک بوو؟",
                    slots: [["دوێنێ", "duh", "دوهی", "دۊەکە", "هیزی"],
                            ["چ ڕۆژێک بوو", "چی ڕۆژ بوو", "چی بوو", "چ ڕۆژ بوو", "کام ڕۆژ بوو", "çi roj bû", "kîjan roj bû", "چ ڕۆژ بی"]]),
        CommandSpec(id: .month, title: "چ مانگێکە؟",
                    slots: [["چ مانگێکە", "ئێستا چ مانگێکە", "ئەم مانگە ناوی چییە", "چ مانگە", "کام مانگە", "لە چ مانگێکداین", "çi meh e", "kîjan meh e", "em di kîjan mehê de ne", "چ هەیڤە", "کیژ هەیڤە"]]),
        CommandSpec(id: .season, title: "چ وەرزێکە؟",
                    slots: [["چ وەرزێکە", "ئێستا چ وەرزێکە", "بەهارە یان زستان", "چ وەرزە", "کام وەرزە", "لە چ وەرزێکداین", "چ فەسڵێکە", "çi demsal e", "kîjan demsal e", "çi werz e", "کیژ وەرزە"]]),
        CommandSpec(id: .sunrise, title: "کەی خۆر هەڵدێت؟",
                    slots: [["خۆر هەڵدێت", "خۆر کەی هەڵدێت", "هەتاو هەڵدێت", "خۆرهەڵاتن", "ڕۆژ هەڵدێت", "roj hiltê", "roj derdikeve", "hilatina rojê", "ڕۆژ هەلدهێت", "هەلاتنا ڕۆژێ"], when]),
        CommandSpec(id: .sunset, title: "کەی خۆر ئاوا دەبێت؟",
                    slots: [["خۆر ئاوا دەبێت", "خۆر کەی ئاوا دەبێت", "ڕۆژ ئاوا دەبێت", "خۆرئاوابوون", "ڕۆژئاوابوون", "roj diçe ava", "roj ava dibe", "avabûna rojê", "ڕۆژ ئاڤا دبیت", "ئاڤابوونا ڕۆژێ"], when]),
        // «لە» is what tells it from "what time is it?": the country must stay in `rest`.
        CommandSpec(id: .timeAbroad, title: "لە ئەڵمانیا سەعات چەندە؟",
                    slots: [["سەعات چەندە", "ئێستا سەعات چەندە", "کات چەندە", "saet çend e", "niha saet çend e", "سەعەت چەندە", "ساعەت چەنە"], ["لە", "li", "ل", "جە"]],
                    takesRest: true),
        CommandSpec(id: .age, title: "تەمەنم چەندە؟",
                    slots: [["تەمەنم", "عومرم", "من چەند", "temenê min", "emrê min", "ez çend", "عەمرێ من", "ژیێ من", "ئەز چەند"],
                            ["چەندە", "ساڵم", "ساڵانم", "لەدایک بووم", "çend e", "salî me", "ji dayik bûme", "سالیمە", "ژ دایک بوویمە", "چەنە"]],
                    takesRest: true),
        CommandSpec(id: .dayAfterTomorrow, title: "دووسبەی چ ڕۆژێکە؟",
                    slots: [["دووسبەی", "دووبەیانی", "دوو ڕۆژی تر", "دوو سبەی", "پاش سبەی", "ڕۆژی دوای سبەی", "dusibe", "dusibê", "piştî sibê", "دووسبەهی", "پشتی سوبەهی", "دۊسەوای"], whatDay]),
        CommandSpec(id: .weekdayOf, title: "١٥ی ئازار چ ڕۆژێکە؟", slots: [monthNames, whatDay + ["دەکەوێتە چ ڕۆژێک", "کام ڕۆژی هەفتەیە", "dikeve kîjan rojê"]], takesRest: true, unless: ["sibê", "sibe", "سبەی", "duh"]),
        CommandSpec(id: .dayOrNight, title: "ئێستا شەوە یان ڕۆژە؟",
                    slots: [["شەوە یان ڕۆژە", "ڕۆژە یان شەوە", "شەوە یا ڕۆژە", "شەوە یان ڕۆژ", "شەوە یا ڕۆژ", "تاریکە یان ڕووناک", "بەیانییە یان ئێوارەیە", "ئێوارەیە یان بەیانی", "şev e an roj e", "roj e an şev e",
                             "sibe ye an êvar e", "شەڤە یان ڕۆژە", "ڕۆژە یان شەڤە"]]),
        CommandSpec(id: .untilNewYear, title: "چەند ماوە بۆ سەری ساڵ؟",
                    slots: [["سەری ساڵ", "یەکی یەک", "ساڵی نوێ", "سەری ساڵی نوێ", "کریسمس", "serê salê", "sersal", "sala nû", "سەرێ سالێ", "سالا نوی", "ساڵ نوو"], leftOrWhen]),
        CommandSpec(id: .saveBirthday, title: "لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار",
                    slots: [["لەدایکبوونی", "لەدایک بووە", "ji dayik bûye", "çêbûye", "ڕۆژی لەدایکبوونی", "ساڵیادی", "یادی لەدایکبوونی", "rojbûna", "roja jidayikbûna", "ڕۆژا ژدایکبوونا", "ژدایکبوونا"], write + keep],
                    takesRest: true),
        CommandSpec(id: .birthdays, title: "لەدایکبوونەکان پیشان بدە",
                    slots: [["لەدایکبوونەکان", "لەدایکبوون", "ڕۆژی لەدایکبوونی", "لەدایکبوونی کێ", "ساڵیادەکان", "rojbûnan", "rojbûn", "rojbûna kê", "ڕۆژێن ژدایکبوونێ", "ژدایکبوونا کێ"],
                            show + when + ["نزیکە", "ئەم مانگە", "لە پێشە", "nêzîk e", "نێزیکە"]]),
        holy(.eidFitr, "جەژنی ڕەمەزان کەیە؟",
             ["جەژنی ڕەمەزان", "جەژنی فیتر", "جەژنی ڕۆژوو", "جەژنی دوای ڕۆژوو", "جەژنە بچووکەکە", "cejna remezanê", "cejna fitrê", "cejna rojiyê", "جەژنا ڕەمەزانێ", "جەژنا ڕۆژیا", "جەژن ڕەمەزان"]),
        holy(.eidAdha, "جەژنی قوربان کەیە؟",
             ["جەژنی قوربان", "جەژنی حاجییان", "جەژنە گەورەکە", "قوربان", "cejna qurbanê", "cejna mezin", "qurban", "جەژنا قوربانێ", "جەژنا حەجیا", "جەژن قوربان"]),
        holy(.mawlid, "مەولوود کەیە؟",
             ["مەولوود", "ڕۆژی لەدایکبوونی پێغەمبەر", "مەولوودی پێغەمبەر", "لەدایکبوونی پێغەمبەر", "mewlûd", "mewlûda pêxember", "rojbûna pêxember", "مەولیدا پێغەمبەری"]),
        holy(.ashura, "عاشورا کەیە؟", ["عاشورا", "دەی موحەڕەم", "ڕۆژی عاشورا", "دەیەمی موحەڕڕەم", "aşûra", "roja aşûra", "ڕۆژا عاشورا"]),
        holy(.arafah, "ڕۆژی عەرەفە کەیە؟", ["عەرەفە", "ڕۆژی وەستانی حاجییان", "وەستانی عەرەفات", "ڕۆژی عەرەفە", "ڕۆژووی عەرەفە", "eref", "roja erefê", "ڕۆژا عەرەفێ", "عەرەفات"]),
        holy(.hijriNewYear, "سەری ساڵی کۆچی کەیە؟",
             ["سەری ساڵی کۆچی", "ساڵی نوێی ئیسلامی", "sala nû ya îslamî", "یەکی موحەڕەم", "ساڵی نوێی کۆچی", "سەری ساڵی ئیسلامی", "ساڵی هیجری", "serê sala hicrî", "sala hicrî", "sala nû ya hicrî", "سەرێ سالا کۆچی", "سالا هیجری"], unless: ["زایینی", "mîladî"]),
        CommandSpec(id: .iftar, title: "کەی کاتی بەربانگە؟",
                    slots: [["بەربانگ", "ئیفتار", "فتار", "کاتی فتار", "ڕۆژوو بشکێنم", "ڕۆژوو دەشکێنین", "fitar", "îftar", "rojî bişkînim", "ڕۆژیێ بشکێنم", "فتارێ"], left + when.filter { !left.contains($0) }], may: ["کاتی", "کات", "wextê", "dema"]),
        CommandSpec(id: .suhoor, title: "پارشێو تا کەیە؟",
                    slots: [["پارشێو", "سحوور", "ڕۆژوو دەگرم", "لە خواردن بوەستم", "paşîv", "sihûr", "پاشیڤ", "پاششێو", "سەحەری"], left + when.filter { !left.contains($0) } + ["تا کەی", "تا کەیە", "heta kengî", "هەتا کەنگی"]], may: ["کاتی", "کات", "wextê", "dema"]),
        CommandSpec(id: .untilFriday, title: "چەند ماوە بۆ هەینی؟", slots: [["هەینی", "جومعە", "înî", "roja înê", "ئەینی", "جمعە"], leftOrWhen]),
    ]

    // MARK: 27–32 notes and shopping

    private static let debt = ["قەرز", "قەرزی", "قەرزەکە", "قەرزار", "قەرزاری", "قەرز و قۆڵە", "deyn", "qer", "deyndar", "دەین", "قەر"]
    private static let spending = ["خەرجی", "خەرجییەکانم", "خەرجم", "مەسرەف", "مەسرەفم", "خەرجیم", "xerc", "xercê min", "mesref", "mesrefa", "خەرجیێ", "خەرج"]

    private static let last = ["دوایین", "دوا", "کۆتایی", "ئاخیر", "ئەوەی", "dawî", "ya dawî", "دوماهیێ", "ئاخرین"]

    private static let notes: [CommandSpec] = [
        CommandSpec(id: .writeNote, title: "تێبینییەک بنووسە", slots: [note, write], takesRest: true),
        CommandSpec(id: .showNotes, title: "تێبینییەکانم پیشان بدە", slots: [note, show]),
        CommandSpec(id: .deleteNote, title: "دوایین تێبینی بسڕەوە",
                    slots: [note, ["دوایین", "دوا", "کۆتایی", "کۆتا", "ئاخیر", "dawî", "ya dawî", "دوماهیێ", "یا دوماهیێ", "ئاخرین"], delete], careful: true, unless: debt + spending),
        CommandSpec(id: .addToList, title: "نان بخەرە لیستەکەم",
                    slots: [list, ["بخەرە", "بخەرە سەر", "بخەرە ناو", "بخە ناو", "بخە سەر", "بخە", "بیخەرە", "بخەیتە", "زیاد بکە", "زیاد بکەیت", "بنووسە", "پێویستە", "têxî", "lê zêde bike", "zêde bike", "binivîse", "têxe", "زێدە بکە", "بنڤیسە"]], takesRest: true),
        CommandSpec(id: .showList, title: "چی لە لیستەکەمدایە؟",
                    slots: [list + ["لیستەکەمدایە", "لیستەکەمدا هەیە", "lîsteya min de heye", "لیستا من دا هەیە"],
                            ["چی لە", "چی تێدایە", "چی هەیە", "پیشان بدە", "پیشانم بدە", "بخوێنەوە", "çi di", "çi heye", "nîşan bide", "bixwîne", "چ د", "چ هەیە", "نیشا من بدە", "چە ها لە"]]),
        // «شەکر لە لیستەکەم بسڕەوە» must not clear the whole list: "from the list" is one phrase.
        CommandSpec(id: .removeFromList, title: "لە لیستەکەم لایبە",
                    slots: [["لە لیستەکەم", "لە لیست", "لە لیستی کڕین", "لە لیستی بازاڕ", "لە لیستەکە", "لەناو لیستەکەم", "لە قایمەکە", "ji lîsteyê", "ji lîsteya min", "ژ لیستێ", "ژ لیستا من", "جە لیستەکەی"],
                            delete + ["دەریبهێنە", "پێویست نییە", "دەربهێنە", "کەم بکەرەوە", "derxe", "دەرێخە", "دەربێنە"]], takesRest: true, careful: true, unless: debt + spending + note),
        CommandSpec(id: .shareList, title: "لیستەکەم بنێرە", slots: [list + ["لیستەکەم", "لیستا من"], send], careful: true, unless: note),
        CommandSpec(id: .readLastNote, title: "دوایین تێبینیم بۆ بخوێنەوە",
                    slots: [note, ["دوایین", "دوا", "کۆتایی", "تازەکەم", "کۆتا", "ئاخیر", "dawî", "ya dawî", "دوماهیێ", "ئاخرین"], ["بخوێنەوە", "بۆم بخوێنەوە", "بۆ بخوێنەوە", "پیشان بدە", "چی بوو", "چییە",
                            "bixwîne", "nîşan bide", "çi bû", "بخوینە", "نیشا من بدە", "بخوەنەو"]]),
        CommandSpec(id: .findNote, title: "تێبینییەک بدۆزەرەوە",
                    slots: [note, ["بدۆزەرەوە", "بدۆزەوە", "بگەڕێ", "بۆم بدۆزەرەوە", "بگەڕێ بۆ", "دەربارەی", "لەسەر چییە", "bibîne", "lê bigere", "derbarê", "ببینە", "لێ بگەڕە", "پەیدا بکە"]], takesRest: true),
        CommandSpec(id: .shareNote, title: "تێبینییەکەم بنێرە", slots: [note, send], careful: true, may: last),
        CommandSpec(id: .clearNotes, title: "هەموو تێبینییەکانم بسڕەوە",
                    slots: [["هەموو", "هەمووی", "گشت", "گشتیان", "هەموویان", "تێکڕای", "hemû", "gişt", "هەمی", "گشتی"], note, delete], careful: true),
        CommandSpec(id: .rememberThing, title: "لەبیرت بێت شتەکە لە کوێیە",
                    slots: [["لەبیرت بێت", "بۆم بیر بخەوە لە کوێیە", "لەبیری مەکە", "لە بیرت بێت", "لەبیرت بمێنێت", "بیرت بێت", "لەبیری بکە", "بزانە کە", "bila li bîra te be", "bi bîr bîne ku", "li bîra xwe bigire",
                             "ل بیرا تە بیت", "بلا ل بیرا تە بیت", "لەوەرت بوو"]], takesRest: true, unless: ["لەدایک", "سەیارە", "ئۆتۆمبێل", "ترومبێل"]),
        CommandSpec(id: .whereThing, title: "شتەکەم لە کوێ دانا؟",
                    slots: [["لە کوێ دانا", "خستە کوێ", "خستمە کوێ", "لەبیرم چووە لە کوێیە", "لە کوێم دانا", "لە کوێ دامنا", "لە کوێم داناوە", "لە کوێ هەڵمگرت", "کلیلەکەم لە کوێیە", "چاویلکەکەم لە کوێیە", "پاسپۆرتەکەم لە کوێیە",
                             "جزدانەکەم لە کوێیە", "پارەکەم لە کوێیە", "min li ku danî", "li ku danî", "kilîta min li ku ye", "berçavka min li ku ye", "من ل کیرێ دانا", "کلیلا من ل کیرێیە",
                             "ها لە کوو نامەس"]], takesRest: true),
        CommandSpec(id: .writeDebt, title: "قەرز بنووسە", slots: [debt, write], takesRest: true),
        CommandSpec(id: .showDebts, title: "قەرزەکان پیشان بدە", slots: [debt + ["قەرزەکان", "قەرزەکانم"], show + ["چەندە", "چین", "کێ", "چەندم", "çend e", "çi ne", "kê", "چەندن"]]),
        CommandSpec(id: .deleteDebt, title: "دوایین قەرز بسڕەوە", slots: [debt, delete + ["دایەوە", "درایەوە", "دامەوە", "hat dayîn", "هاتە دان"]], careful: true, may: last),
        CommandSpec(id: .writeSpending, title: "خەرجی بنووسە", slots: [spending, write + ["خەرجم کرد", "دا بە", "دامە بە", "min xerc kir"]], takesRest: true),
        CommandSpec(id: .showSpending, title: "خەرجی ئەم مانگە چەندە؟",
                    slots: [spending + ["چەندم خەرج کرد", "چەند پارەم خەرج کردووە", "min çiqas xerc kir"], ["ئەم مانگە", "ئەم مانگە چەندە", "مانگ", "چەندە", "چەند بوو", "پیشان بدە", "پیشانم بدە",
                            "vê mehê", "çiqas e", "nîşan bide", "ڤێ هەیڤێ", "ئێ مانگە"]], may: ["ئەم مانگە", "vê mehê", "çiqas e", "چەندە"]),
        CommandSpec(id: .deleteSpending, title: "دوایین خەرجی بسڕەوە", slots: [spending, delete], careful: true, may: last),
        CommandSpec(id: .clearList, title: "لیستەکەم بسڕەوە",
                    slots: [list + ["لیستەکەم", "لیستا من"], ["بسڕەوە", "پاکی بکەرەوە", "بەتاڵی بکەرەوە", "خاڵی بکەوە", "خاڵی بکەرەوە", "هەمووی بسڕە", "بەتاڵ بکە", "هەمووی لابە", "هەمووی بسڕەوە", "بسڕیتەوە", "نوێی بکەرەوە", "jê bibe", "paqij bike", "vala bike", "ژێ ببە", "ڤالا بکە", "پاک بکە"]], careful: true, may: ["هەموو", "hemû", "هەمی"]),
    ]

    // MARK: the person and the family

    private static let about: [CommandSpec] = [
        CommandSpec(id: .saveMyNumber, title: "ژمارەی خۆم بنووسە", slots: [myNumber, write + keep], takesRest: true),
        CommandSpec(id: .showMyNumber, title: "ژمارەی خۆم چەندە؟", slots: [myNumber, show + ["چەندە", "پێم بڵێ", "لەبیر نییە", "چییە", "چەند بوو", "çend e", "çi ye", "چەنە"]]),
        CommandSpec(id: .saveAddress, title: "ناونیشانم بنووسە", slots: [address, write + keep], takesRest: true),
        CommandSpec(id: .showAddress, title: "ناونیشانم چییە؟", slots: [address, show + ["چییە", "پێم بڵێ", "چی بوو", "لە کوێیە", "چەندە", "çi ye", "li ku ye", "چیە"]]),
        CommandSpec(id: .familyNames, title: "خێزانەکەم کێن؟",
                    slots: [["خێزانەکەم", "خێزان", "بنەماڵەکەم", "کەسوکارم", "ناوی خێزانەکەم", "malbata min", "malbat", "navên malbatê", "مالباتا من", "خێزانا من", "خانەوادەم"],
                            ["کێن", "کێ و کێن", "ناوی", "پێم بڵێ", "کێ هەیە", "ناویان چییە", "ناوەکانیان", "بڵێ", "kî ne", "çi ne", "navên", "کینە", "ناڤێن", "کین"]]),
        CommandSpec(id: .familyNumber, title: "ژمارەی کوڕەکەم چەندە؟",
                    slots: [["ژمارەی", "ژمارە تەلەفۆنی", "مۆبایلی", "ژمارە", "ژمارەی تەلەفۆنی", "نمرەی", "ژمارەی مۆبایلی", "hejmara", "nimreya", "hejmara telefona", "ژمارا", "نمرەیا"],
                            ["چەندە", "پێم بڵێ", "پێ بڵێ", "چییە", "چەند بوو", "çend e", "çi ye", "چەنە"]], takesRest: true, unless: ["هەنگاو", "gavên", "ئیسعاف", "پۆلیس", "ambulans", "polîs", "خۆم", "دۆلار", "دینار", "dolar", "dînar"]),
    ]
    private static let myNumber = ["ژمارەی خۆم", "ژمارەکەی خۆم", "ژمارەی مۆبایلەکەم", "ژمارەی تەلەفۆنەکەم", "ژمارەی من", "ژمارەکەم", "ژمارە تەلەفۆنەکەم",
                                   "ژمارەی مۆبایلی من", "hejmara min", "hejmara min a xwe", "hejmara telefona min", "nimreya min", "ژمارا من", "ژمارا من یا خۆ",
                                   "نمرەی خۆم"]
    private static let address = ["ناونیشانم", "ناونیشان", "ناونیشانەکەم", "ناونیشانی ماڵەکەم", "ئەدرەسم", "عینوانم", "navnîşana min", "navnîşan", "adresa min", "ناڤونیشانێ من", "ئادرەسم"]

    // MARK: small pleasant things

    private static let say = ["بڵێ", "پێ بڵێ", "لێ بپرسە", "بۆ بکە", "بۆم بڵێ", "پێم بڵێ", "بۆ بڵێ", "بگێڕەوە", "بۆم بگێڕەوە", "بۆ بگێڕەوە", "دەزانیت", "bêje", "ji min re bêje", "vebêje", "بێژە", "بۆ من بێژە", "ڤەگێڕە", "بۊش", "واچە"]

    private static let pleasant: [CommandSpec] = [
        CommandSpec(id: .proverb, title: "پەندێکم بۆ بڵێ",
                    slots: [["پەند", "gotineke bav û kalan", "قسەی پێشینان", "پەندێک", "پەندی پێشینان", "قسەی نەستەق", "قسەیەکی نەستەق", "پەندێکی کوردی", "gotina pêşiyan", "gotineke pêşiyan", "گۆتنا پێشیان", "گۆتنەکا پێشیان", "مەسەل"], say]),
        CommandSpec(id: .riddle, title: "مەتەڵێکم بۆ بڵێ", slots: [["مەتەڵ", "mamikekê", "مەتەڵێکم", "مەتەڵێک", "مەتەڵۆک", "هەڵهێنان", "mamik", "mamikek", "tiştanok", "مامک", "مامکەک", "چیستان"], say], unless: ["وەڵام", "جواب", "bersiv", "بەرسڤ"]),
        CommandSpec(id: .riddleAnswer, title: "وەڵامی مەتەڵەکە چییە؟",
                    slots: [["وەڵامی مەتەڵەکە", "جوابی مەتەڵەکە", "مەتەڵەکە هەڵبهێنە", "مەتەڵەکە چی بوو", "وەڵامەکە چییە", "وەڵامەکەی چییە", "وەڵامی مەتەڵ چی بوو", "نازانم وەڵامەکە بڵێ", "bersiva mamikê", "bersiv çi ye", "بەرسڤا مامکێ", "بەرسڤ چیە",
                             "جواوەکەی چەس"]]),
        CommandSpec(id: .story, title: "چیرۆکێکم بۆ بگێڕەوە",
                    slots: [["چیرۆک", "hikayet", "چیرۆکێک", "حیکایەت", "ئەفسانە", "ئەفسانەیەک", "حەکایەت", "çîrok", "çîrokek", "çîrokekê", "چیرۆکەک", "چیرۆکەکێ", "حەقایەت"], say]),
        CommandSpec(id: .dice, title: "زار هەڵبدە", slots: [["زار", "زارەکە", "تاوڵە", "zar", "zaran", "زاران", "تاس"], ["هەڵبدە", "zaran bavêje", "بهاوێ", "هەڵدە", "بهاوێژە", "فڕێ بدە", "bavêje", "باڤێژە", "باوێژە"]]),
        CommandSpec(id: .coin, title: "شێر یان خەت",
                    slots: [["شێر یان خەت", "شێر یا خەت", "شیر و خەت", "پارە هەڵبدە", "سکە هەڵبدە", "sikeyekê bavêje", "سکەیەک هەڵبدە", "پارەیەکی ئاسن هەڵدە", "pere bavêje hewayê", "قورعە بکە", "şêr an xet", "pere bavêje", "شێر ئان خەت", "شیر یا خەت"]]),
    ]

    // MARK: 3, 33–38, 82–87 places

    private static let car = ["ئۆتۆمبێل", "سەیارە", "ترومبێل", "ماشێن", "سەیارەکەم", "ئۆتۆمبێلەکەم", "erebe", "otomobîl", "tirimpêl", "seyare", "erebeya min",
                              "seyareya min", "ترومبێلا من", "ماشین"]

    private static func near(_ id: VoiceCommandID, _ title: String, _ place: [String], unless: [String] = []) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [nearest, place],
                    may: ["لێرە", "هەیە", "بچمە", "بچم بۆ", "ڕێگام پێ بڵێ", "ڕێگام پیشان بدە", "زوو", "ئەم ناوچەیە", "کوێیە", "ez dixwazim herim", "heye", "li vir"], unless: unless)
    }

    private static let places: [CommandSpec] = [
        CommandSpec(id: .goHome, title: "بمبە بۆ ماڵەوە",
                    slots: [["ماڵەوە", "بۆ ماڵەوە", "ماڵ", "mal", "مال", "ماڵەو", "یانە"],
                            ["بمبە", "بمبەوە", "بمبەرەوە", "بمبەیتەوە", "بمگەیەنە", "بمگەیەنەوە", "ڕێگای", "چۆن بگەڕێمەوە", "بگەڕێمەوە", "ڕێی", "ون بووم", "ڕێگام پێ بڵێ", "vegerim", "ڕێگام پیشان بدە", "چۆن بچمەوە", "دەمەوێت بچمەوە", "بچمەوە", "ez dixwazim herim", "ez çawa herim", "min bibe", "riya", "من ببە", "ڕێکا"]]),
        near(.nearPharmacy, "نزیکترین دەرمانخانە", ["دەرمانخانە", "سەیدەلی", "سەیدەلییە", "dermanxane", "eczane", "داروخانە"]),
        near(.nearHospital, "نزیکترین نەخۆشخانە", ["نەخۆشخانە", "فریاکەوتن", "خەستەخانە", "nexweşxane", "xestexane", "بیمارستان"]),
        near(.nearMosque, "نزیکترین مزگەوت", ["مزگەوت", "mizgeft", "camî", "مزگەفت"]),
        near(.nearShop, "نزیکترین دوکان", ["دوکان", "مارکێت", "سوپەرمارکێت", "بازاڕ", "dikan", "market", "مەغازە"]),
        near(.nearPetrol, "نزیکترین بەنزینخانە", ["بەنزینخانە", "بەنزین", "benzînê bistînim", "پەمپی بەنزین", "benzînxane", "benzîn", "پەمپ بەنزین"]),
        CommandSpec(id: .whereAmI, title: "من لە کوێم؟",
                    slots: [["من لە کوێم", "لە کوێم", "ئێستا لە کوێم", "ئێرە کوێیە", "شوێنم پیشان بدە", "شوێنەکەم پیشان بدە", "ون بووم", "نازانم لە کوێم", "ez winda bûme", "ez li ku me", "ez li ku derê me", "ev der ku ye", "ئەز ل کیرێمە", "ئێرە کوورەیە"]]),
        near(.nearBakery, "نزیکترین نانەواخانە", ["نانەواخانە", "نانەوا", "nanê germ bikirim", "نانی گەرم بکڕم", "نان بکڕم", "فڕن", "nanpêjxane", "nanpêj", "firne", "نانەوایی"]),
        near(.nearBank, "نزیکترین بانک", ["بانک", "بانق", "bank"]),
        near(.nearDoctor, "نزیکترین دکتۆر", doctor + ["عەیادە"], unless: ["ددان", "diranan", "ددانان"]),
        near(.nearRestaurant, "نزیکترین چێشتخانە", ["چێشتخانە", "lokanta", "خواردنگە", "نان بخۆم", "ڕێستۆرانت", "مەتعەم", "xwaringeh", "restoran", "خوارنگەه"]),
        near(.nearPark, "نزیکترین پارک", ["پارک", "bexçe", "باخچە", "park", "baxçe"]),
        near(.nearDentist, "نزیکترین پزیشکی ددان",
             ["پزیشکی ددان", "bijîşkê didanan", "ددانم", "ددان", "دکتۆری ددان", "ددانساز", "حەکیمی ددان", "doktorê diranan", "bijîşkê diranan", "diransaz", "دکتۆرێ ددانان", "نۆژدارێ ددانان", "دکتۆر دنیان", "دەنانساز"]),
        near(.nearOptician, "نزیکترین چاویلکەفرۆش",
             ["چاویلکەفرۆش", "چاویلکەساز", "دوکانی چاویلکە", "چاویلکە", "بەرچاڤک", "dikana berçavkan", "عەینەک", "دوکانی عەینەک", "berçavkfiroş", "firoşgeha berçavkan", "berçavk", "چاڤیلکەفرۆش", "عەینەکساز", "عەینەکفرۆشی"]),
        near(.nearPolice, "نزیکترین بنکەی پۆلیس",
             ["بنکەی پۆلیس", "پۆلیسخانە", "پۆلیس", "مەرکەزی شورتە", "شورتە", "ئاساییش", "polîsxane", "qereqol", "navenda polîsan", "polîs", "بنگەهێ پۆلیسان", "کەلانتەری", "پاسگا"]),
        near(.nearCafe, "نزیکترین چایخانە", ["چایخانە", "چایەک بخۆمەوە", "قاوەخانە", "کافێ", "کافتریا", "کۆفی شۆپ", "çayxane", "qehwexane", "kafe", "چایخانێ", "قەوەخانە"]),
        near(.nearHotel, "نزیکترین هوتێل", ["هوتێل", "هۆتێل", "شوێنێک بنووم", "ئوتێل", "مێوانخانە", "otêl", "hotel", "mêvanxane", "میوانخانە", "مسافرخانە"]),
        near(.nearToilet, "نزیکترین تەوالێت", ["تەوالێت", "بچمە سەر ئاو", "ئاودەست", "ئاودەستخانە", "دەستشۆر", "tuwalet", "destşok", "avdestxane", "تەوالێتێ", "ئاڤدەستخانە", "دەسشووری"]),
        near(.nearBusStation, "نزیکترین گەراج",
             ["گەراج", "گەراجی پاس", "وێستگەی پاس", "پاس", "سواری پاس بم", "وێستگە", "otogar", "rawestgeha otobusê", "rawestgeh", "garaj", "ڕاوەستگەها پاسێ", "ترمیناڵ", "ئیستگا"]),
        near(.nearButcher, "نزیکترین قەسابخانە", ["قەسابخانە", "قەساب", "goşt bikirim", "گۆشتی تازە بکڕم", "گۆشت بکڕم", "گۆشتفرۆش", "qesab", "qesabxane", "goştfiroş", "گۆشتفرۆشی", "قەسابی"]),
        near(.nearGreengrocer, "نزیکترین سەوزەفرۆش",
             ["سەوزەفرۆش", "دوکانی سەوزە", "سەوزە", "میوەفرۆش", "دکانا فێقی", "سەوزە و میوە", "سەوزەفرۆشی", "fêkîfiroş", "sebzefiroş", "manav", "فێقیفرۆش", "میوەفرۆشی"]),
        near(.nearMechanic, "نزیکترین فیتەر",
             ["فیتەر", "میکانیک", "hosta", "hostayek", "ئۆتۆمبێلەکەم چاک بکەم", "وەستای سەیارە", "چاککردنەوەی ئۆتۆمبێل", "وەرشەی سەیارە", "mekanîk", "tamîrxane", "mekanîkê erebeyan", "فیتەرێ ترومبێلان", "مکانیکی"]),
        near(.nearBarber, "نزیکترین سەرتاشخانە", ["سەرتاشخانە", "دوکانی سەرتاشین", "قژم ببڕم", "porê xwe kurt bikim", "سەرتاش", "دەلاک", "بەربەر", "berber", "kuafor", "sertaş", "سەرتاشی", "ئارایشگا"]),
        near(.nearExchange, "نزیکترین سەڕاف", ["سەڕاف", "dolaran biguherînim", "گۆڕینەوەی دراو", "ئاڵوگۆڕی پارە", "پارەگۆڕ", "دۆلار گۆڕینەوە", "sarraf", "guhertina pereyan", "pereguhêr", "سەرافخانە", "سەڕافی"]),
        // «دانا» (parked) and «کوێ» tell the two apart.
        CommandSpec(id: .saveCar, title: "ئۆتۆمبێلەکەم لێرە دانا",
                    slots: [car, ["لێرە دانا", "ل ڤێرە ڕاگرت", "شوێنەکەی هەڵبگرە", "هەڵبگرە", "لەبیری مەکە", "لەبیرت بێت", "ئێرە شوێنی", "لێرەیە", "لێرەم دانا", "لێرە وەستاند", "لێرە ڕاگرت", "شوێنی پاشەکەوت بکە", "li vir danî", "li vir e", "li vir park kir",
                                  "ل ڤێرە دانا", "ل ڤێرەیە", "ها لێرە"]]),
        CommandSpec(id: .findCar, title: "ئۆتۆمبێلەکەم لە کوێیە؟",
                    slots: [car, whereIs + ["لە کوێم دانا", "لە کوێ ڕاگرتبوو", "لە کوێ دانا", "لە کوێم وەستاند", "بمبە بۆ لای", "li ku danî", "min bibe", "ل کیرێ دانا", "ها لە کوو"]], unless: ["چاک بکەم"]),
        CommandSpec(id: .saveHome, title: "ئێرە وەک ماڵەکەم پاشەکەوت بکە",
                    slots: [["ئێرە ماڵەکەمە", "ئێرە ماڵی منە", "ئەم شوێنە وەک ماڵەوەم دابنێ", "ئێرە بکە بە ماڵی من", "vî cihî wekî mala min qeyd bike", "ئێرە ماڵی منە هەڵیبگرە", "لە ماڵی خۆمم شوێنەکەی تۆمار بکە", "ئێرە ماڵمە", "ئێرە وەک ماڵەکەم پاشەکەوت بکە", "شوێنی ماڵەکەم پاشەکەوت بکە", "ماڵەکەم لێرەیە", "ev der mala min e",
                             "vê derê wek mala min tomar bike", "cihê mala min tomar bike", "mala min li vir e", "ئەڤێرە مالا منە", "ڤێرە وەک مالا من تۆمار بکە", "ئێرە ماڵمانە"]],
                    careful: true),
        CommandSpec(id: .goTo, title: "بمبە بۆ شوێنێک",
                    slots: [["بمبە بۆ", "ڕێگای", "بمگەیەنە", "بمبەیت بۆ", "چۆن بچم بۆ", "ڕێگام پیشان بدە بۆ", "ڕێگای چوون بۆ", "دەمەوێت بچم بۆ", "min bibe", "ez çawa biçim", "من ببە"]], takesRest: true, unless: ["facebook", "whatsapp", "youtube", "peyam", "فەیسبووک"]),
    ]

    // MARK: 1, 2, 39–45, 88–91 other apps and the camera

    private static func app(_ id: VoiceCommandID, _ title: String, _ name: [String]) -> CommandSpec {
        CommandSpec(id: id, title: title, slots: [name, open + ["پیشان بدە", "پیشانم بدە", "nîşan bide", "نیشا من بدە"]], may: ["بەرنامەی", "بچمە ناو", "بچمە سەر", "مۆبایلەکە", "bernameya"])
    }

    private static let apps: [CommandSpec] = [
        app(.openWhatsApp, "واتساپ بکەرەوە", ["واتساپ", "وەتساپ", "whatsapp"]),
        app(.openCamera, "کامێرا بکەرەوە", ["کامێرا", "کامێرای مۆبایلەکە", "وێنە بگرم", "kamera"]),
        app(.openYouTube, "یوتیوب بکەرەوە", youTube),
        app(.openFacebook, "فەیسبووک بکەرەوە", ["فەیسبووک", "فەیس", "facebook"]),
        app(.openMessenger, "مەسنجەر بکەرەوە", ["مەسنجەر", "messenger"]),
        app(.openViber, "ڤایبەر بکەرەوە", ["ڤایبەر", "viber"]),
        app(.openInstagram, "ئینستاگرام بکەرەوە", ["ئینستاگرام", "ئینستا", "instagram"]),
        app(.openTikTok, "تیکتۆک بکەرەوە", ["تیکتۆک", "tiktok"]),
        app(.openTelegram, "تێلێگرام بکەرەوە", ["تێلێگرام", "telegram"]),
        app(.openSnapchat, "سناپچات بکەرەوە", ["سناپچات", "سناپ", "snap", "snapchat"]),
        // The app is offline, so it can only open the phone's own Weather app.
        CommandSpec(id: .openWeather, title: "کەشوهەوا چۆنە؟",
                    slots: [["کەشوهەوا", "دەرەوە", "li derve", "کەش و هەوا", "هەوا", "ئاووهەوا", "وەزعی هەوا", "پلەی گەرمای دەرەوە", "hewa", "rewşa hewayê", "keşûhewa", "سەقا", "ئاو و هەوا"],
                            ["چۆنە", "ساردە یان گەرم", "ساردە", "sar e an germ e", "باران دەبارێ", "باران هەیە", "گەرمە", "چۆن دەبێت", "چۆنە ئەمڕۆ", "چۆنە سبەی", "چییە", "ساردە یان گەرمە", "باران دەبارێت", "پیشان بدە", "پیشانم بدە", "بکەرەوە",
                             "çawa ye", "çawa be", "çi ye", "nîşan bide", "veke", "چەوانە", "دێ چەوا بیت", "چۊنە", "چۆنەن"]], unless: weatherTold),
        app(.openCalendar, "ڕۆژژمێر بکەرەوە", ["ڕۆژژمێر", "ڕۆژژمێرم", "ساڵنامە", "تەقویم", "کالێندەر", "salname", "teqwîm", "rojjimêr", "ڕۆژژمێری"]),
        CommandSpec(id: .openPhotos, title: "ئەلبوومی وێنەکان بکەرەوە",
                    slots: [["ئەلبوومی وێنەکان", "ئەلبووم", "بەرنامەی وێنەکان", "گەلەری", "وێنەکان", "وێنەکانی مۆبایلەکە", "وێنەکانم", "ڕەسمەکان", "ڕەسمەکانم", "albûma wêneyan", "albûm", "galerî", "wêneyan", "wêneyên min",
                             "ئەلبووما وێنان", "وێنێن من", "عەکسەکان"], open + ["پیشان بدە", "پیشانم بدە", "nîşan bide", "نیشا من بدە"]]),
        app(.openMusic, "بەرنامەی گۆرانی بکەرەوە", ["بەرنامەی گۆرانی", "گۆرانی", "بەرنامەی مۆسیقا", "گوێ لە مۆسیقا بگرم", "گۆرانییەکان", "مۆسیقا", "میوزیک", "muzîk", "stran", "مووزیک", "ستران", "مۊسیقی"]),
        app(.openMessages, "نامەکان بکەرەوە", ["نامەکان", "SMS", "پەیامەکان", "کورتەنامەکان", "بەرنامەی مەسجەکانم", "نامەکانم", "بەرنامەی نامە", "مەسجەکان", "ئێس ئێم ئێس", "peyam", "mesaj", "نامەیان", "پەیام"]),
        app(.openEmail, "ئیمەیڵ بکەرەوە", ["ئیمەیڵ", "e-poste", "ئیمێڵ", "ئیمەیڵەکانم", "پۆستی ئەلیکترۆنی", "email", "e-name", "ئیمەیل"]),
        app(.openGoogleMaps, "گووگڵ ماپ بکەرەوە", ["گووگڵ ماپ", "xerîteya google", "گووگڵ ماپس", "نەخشەی گووگڵ", "google maps", "nexşeya google", "نەخشەیا گووگڵی", "گووگڵ مەپ"]),
        app(.openTranslate, "وەرگێڕی گووگڵ بکەرەوە",
            ["وەرگێڕی گووگڵ", "وەرگێڕ", "تەرجومە", "گووگڵ ترانسلەیت", "بەرنامەی وەرگێڕان", "wergêra google", "wergêr", "google translate", "وەرگێڕێ گووگڵ", "مترجم"]),
        app(.openBrowser, "ئینتەرنێت بکەرەوە", ["ئینتەرنێت", "سەفاری", "گووگڵ", "وێبگەڕ", "بچمە ناو ئینتەرنێت", "کرۆم", "înternet", "safari", "google", "gerok", "ئینتەرنێتێ"]),
        CommandSpec(id: .searchGoogle, title: "لە گووگڵ بگەڕێ", slots: [["گووگڵ", "google"], search], takesRest: true),
        CommandSpec(id: .searchYouTube, title: "لە یوتیوب بگەڕێ", slots: [youTube, search], takesRest: true),
        CommandSpec(id: .selfie, title: "وێنەی خۆم بگرە",
                    slots: [["وێنەی خۆم", "وێنەی دەموچاوی خۆم", "ڕەسمێکم", "وێنەیەکم", "ڕەسمی خۆم", "سێلفی", "wêneyê min", "selfî", "وێنێ من", "ڕەسمێ من"],
                            ["بگرە", "بۆم بگرە", "بکێشە", "بگریت", "هەڵبگرە", "bikişîne", "bigire"]]),
    ]

    // MARK: 46–55, 92–100 the phone and this app

    private static let phone: [CommandSpec] = [
        CommandSpec(id: .isCharging, title: "مۆبایلەکە شەحن دەبێت؟",
                    slots: [["شەحن", "مۆبایلەکە شەحن", "شارژ", "şarj", "telefon şarj"],
                            ["دەبێت", "şarj digire", "دەبێتەوە", "ئیش دەکات", "digire", "دەبێ", "دەکرێت", "دەکات", "لەسەر شەحنە", "بە شەحنەوەیە", "li ser şarjê ye", "dibe", "tê kirin", "دبیت"]]),
        CommandSpec(id: .isOnline, title: "ئینتەرنێت هەیە؟",
                    slots: [["ئینتەرنێت", "net", "هێڵی ئینتەرنێت", "نێت", "وایفای", "înternet", "wifi"], ["هەیە", "ماوە", "کار دەکات", "هاتووە", "بڕاوە", "بەستراوە", "hatiye", "heye", "kar dike", "کار دکەت", "هەس", "هەن"]]),
        CommandSpec(id: .freeSpace, title: "چەند بۆشایی ماوە؟",
                    slots: [howMuch + ["میمۆری", "مۆبایل", "hafize", "telefon"], ["بۆشایی ماوە", "بۆشایی", "tije bûye", "جهێ ڤالا", "پڕ بووە", "شوێنی بەتاڵ", "جێگا ماوە", "جێگای بەتاڵ", "میمۆری ماوە", "cih maye", "cihê vala", "valahî", "جهـ مایە", "جا مەنیە"]]),
        CommandSpec(id: .biggerText, title: "نووسینەکە گەورەتر بکە",
                    slots: [["نووسین", "نووسینەکەم", "پیتەکان", "دەق", "خەت", "پیت", "nivîs", "tîp", "نڤیسین"],
                            ["گەورەتر بکە", "pir hûr in", "گەورەی بکە", "وردە نایبینم", "گەورە بکە", "گەورە", "گەورەتر بکەیت", "زۆر بچووکە", "نابینم", "گەورەتر", "pir biçûk e", "mezintir bike", "mezin bike", "مەزنتر لێ بکە", "مەزن بکە", "گەورا بکە"]]),
        CommandSpec(id: .smallerText, title: "نووسینەکە بچووکتر بکە",
                    slots: [["نووسین", "دەق", "خەت", "پیت", "nivîs", "tîp", "نڤیسین"],
                            ["بچووکتر بکە", "ورد بکەرەوە", "وردتر بکە", "hûrtir", "بچووک بکە", "بچووک", "بچووکتر بکەیت", "زۆر گەورەیە", "بچووکتر", "pir mezin e", "biçûktir bike", "biçûk bike", "بچیکتر لێ بکە", "بچیک بکە", "بۊچگ بکە"]]),
        CommandSpec(id: .darkScreen, title: "شاشەکە ڕەش بکە",
                    slots: [screen, ["دابنێ دۆخی شەو", "ڕەش بکە", "با ڕەش بێت", "tarî bike", "ڕەش", "ڕەشی بکە", "تاریک بکە", "دۆخی شەو", "ڕەنگی تاریک", "reş bike", "reş", "سیاو"]]),
        CommandSpec(id: .lightScreen, title: "شاشەکە سپی بکە",
                    slots: [screen, ["سپی بکە", "ronî", "ڕووناک و سپی بێت", "با سپی بێت", "سپی", "سپیی بکە", "ڕوون بکە", "دۆخی ڕۆژ", "ڕەنگی ڕوون", "spî bike", "spî", "چەرمگ", "چەرمە"]]),
        CommandSpec(id: .normalText, title: "نووسینەکە ئاسایی بکەرەوە",
                    slots: [["نووسین", "دەق", "خەت", "پیت", "nivîs", "tîp", "نڤیسین"],
                            ["ئاسایی بکەرەوە", "ئاسایی بکە", "وەک خۆی لێ بکەرەوە", "bike wekî berê", "halê normal", "وەک خۆی لێ بکەوە", "بگەڕێنەوە بۆ جاران", "وەک جاران لێ بکە", "بگەڕێنەوە ئاسایی", "asayî bike", "wek berê bike", "normal bike",
                             "ئاسایی لێ بکە", "وەک بەرێ لێ بکە", "عادی بکە"]]),
        // iOS lets no app change the volume: it says how loud it is and which button to press.
        CommandSpec(id: .volume, title: "دەنگەکە بەرز بکەرەوە",
                    slots: [["دەنگ", "دەنگەکە", "دەنگی مۆبایلەکە", "deng", "dengê telefonê", "دەنگێ مۆبایلێ"],
                            ["بەرز بکەرەوە", "بەرز بکەوە", "گوێم لێ نییە", "باش نابیستم", "بەرزتر بکەرەوە", "بەرز بکە", "زیاد بکە", "زیاتر بکە", "نزم بکەرەوە", "نزمتر بکە", "کەم بکەرەوە", "کەمتر بکە", "چەندە", "کزە",
                             "bilind bike", "bilindtir bike", "zêde bike", "kêm bike", "nizm bike", "çiqas e", "بلند بکە", "بلندتر لێ بکە", "نزم بکە", "کێم بکە", "زیای بکە"]]),
        CommandSpec(id: .keepScreenOn, title: "با شاشەکە هەڵکراو بمێنێتەوە",
                    slots: [screen, ["هەڵکراو بمێنێتەوە", "با هەڵکراو بێت", "با نەکوژێتەوە", "nehêle vemire", "تاریک نەبێت", "مەهێڵە تاریک ببێت", "مەیکوژێنەوە", "کراوە بێت", "کراوە بمێنێتەوە", "vekirî bimîne", "bila neyê girtin",
                                     "bila venemire", "ڤەکری بمینیت", "بلا نەڤەمریت", "ڕۆشن بمینێ"]]),
        CommandSpec(id: .letScreenSleep, title: "با شاشەکە خۆی بکوژێتەوە",
                    slots: [screen, ["خۆی بکوژێتەوە", "لەخۆوە بکوژێتەوە", "با بکوژێتەوە", "بکوژێتەوە", "بکوژێنەوە", "دابخرێت", "bi xwe vemire", "bila vemire", "bila bê girtin", "ب خۆ ڤەمریت",
                                     "بلا ڤەمریت", "خاموش بوو"]], unless: ["nehêle", "مەهێڵە", "نەکوژێتەوە", "nehêle vemire"]),
        app(.openSettings, "ڕێکخستنەکان بکەرەوە", ["ڕێکخستنەکان", "ڕێکخستن", "سێتینگ", "mîheng", "sazkarî", "ڕێکخستنان", "تەنزیمات"]),
        CommandSpec(id: .copyText, title: "قسەکەم کۆپی بکە",
                    slots: [mySaid, ["کۆپی بکە", "کۆپی", "لەبەری بگرەوە", "kopî bike", "kopî"]]),
        CommandSpec(id: .shareText, title: "قسەکەم بنێرە", slots: [mySaid, send], careful: true),
        CommandSpec(id: .showHistory, title: "مێژوو پیشان بدە",
                    slots: [["مێژوو", "قسەکانی پێشوو", "پێشتر چیم گوتووە", "چیم گوتووە", "پێشتر چیم وت", "قسە کۆنەکان", "dîrok", "gotinên berê", "دیرۆک", "ئاخفتنێن بەرێ"], show + ["چیم گوتووە", "گوتوومن", "پێشتر"]], unless: ["کێش", "زەخت", "شەکرە", "خەو", "ئازار", "kîlo", "tansiyon"]),
        CommandSpec(id: .magnify, title: "شتەکەم بۆ گەورە بکە",
                    slots: [["شتەکە", "شتەکەم", "زەڕەبین", "بە کامێرا", "tişt", "vî tiştî", "تشت", "چشتە", "چێوە"],
                            ["بۆ گەورە بکە", "بۆ گەورە بکەوە", "بکەرەوە", "گەورە بکە", "گەورەتر بکە", "mezin bike", "mezintir bike", "مەزن بکە", "گەورا بکە"]]),
        CommandSpec(id: .findPhone, title: "مۆبایلەکەم لە کوێیە؟",
                    slots: [["مۆبایل", "مۆبایلەکەم", "تەلەفۆنەکەم", "mobîl", "telefona min", "تەلەفۆنا من"], whereIs]),
        CommandSpec(id: .dialPad, title: "ژمارەکان پیشان بدە",
                    slots: [["ژمارەکان", "خۆم ژمارە", "ژمارە", "نمرە", "hejmar", "nimre", "ژمار"], show + ["لێ بدەم"]]),
        CommandSpec(id: .emergencyNumbers, title: "ژمارەکانی فریاکەوتن پیشان بدە",
                    slots: [["ژمارەکانی", "ژمارە", "نمرە", "hejmar", "nimre"],
                            ["فریاکەوتن", "حاڵەتی خراپ", "ئیسعاف و پۆلیس", "ئیسعاف", "پۆلیس", "ئاگرکوژێنەوە", "acîl", "lezgîn", "polîs", "ambulans", "هەوارهاتن"],
                            ["پیشان بدە", "پیشانم بدە", "نیشان بدە", "چەندە", "چییە", "nîşan bide", "çi ye", "çend e", "نیشا من بدە", "چیە"]]),
        CommandSpec(id: .listenAgain, title: "دووبارە گوێ بگرە",
                    slots: [again, ["گوێ بگرە", "باش تێنەگەیشتی", "گوێم لێ بگرە", "گوێم لێ بگرەوە", "گوێ بگرەوە", "گوێم لێ ڕابگرە", "min guhdarî bike", "guhdarî bike", "guhdariya min bike", "guh bide", "گوهدار بکە", "گوهێ خۆ بدە", "گووش بە"]]),
        CommandSpec(id: .changeDialect, title: "شێوەزار بگۆڕە",
                    slots: [["شێوەزار", "zimên", "زاراوە", "شێوەزارەکە", "زمان", "لەهجە", "zarava", "ziman", "زاراڤ", "زوان"], ["بگۆڕە", "bike kurmancî", "bike soranî", "بکە بە سۆرانی", "بکە بە کرمانجی", "بکە بە بادینی", "هەڵبژێرم", "هەڵبژێرە", "biguherîne", "بگوهۆڕە"]]),
        CommandSpec(id: .showCommands, title: "هەموو فەرمانەکان پیشان بدە",
                    slots: [["فەرمانەکان", "چی دەزانیت بیکەیت", "داوای چیت لێ بکەم", "چی بڵێم", "هەموو فەرمانەکان", "ferman", "hemû ferman", "هەمی فەرمان"],
                            ["پیشان بدە", "پیشانم بدە", "نیشان بدە", "چین", "تۆ", "دەتوانم", "nîşan bide", "çi ne", "نیشا من بدە", "چنە"]]),
        // Careful: it can delete what was just added.
        CommandSpec(id: .undo, title: "پاشگەز بەرەوە",
                    slots: [["پاشگەز بەرەوە", "wekî berê lê bike", "پاشگەز بکەوە", "وەک خۆی لێ بکەوە", "پاشگەز بوومەوە", "پەشیمان بوومەوە", "بیگەڕێنەرەوە", "گەڕاندنەوە", "هەڵەم کرد", "وەک پێشوو لێ بکەرەوە", "min şaş kir", "وەک خۆی لێ بکەرەوە", "بیگەڕێنەوە", "paşve vegerîne", "poşman bûm", "پەشیمان بووم", "ڤەگەڕینە"]], careful: true),
    ]

    // MARK: Other ways to build the same request: other words in the middle, or no separate verb. Not shown in the list.

    private static let otherWays: [CommandSpec] = [
        way(.sunrise, ["خۆر", "هەتاو", "ڕۆژ", "roj"], ["هەڵدێت", "هەڵدێ", "دەردەکەوێت", "hiltê", "derdikeve", "هەلدهێت"], when),
        way(.sunset, ["خۆر", "هەتاو", "ڕۆژ", "roj"], ["ئاوا دەبێت", "ئاوا دەبێ", "diçe ava", "ava dibe", "ئاڤا دبیت"], when),
        way(.iftar, ["کەی", "سەعات چەند", "kengî", "کەنگی"], ["ڕۆژوو بشکێنم", "ڕۆژوو دەشکێنین", "rojiyê vekim", "ڕۆژیێ ڤەکەم"]),
        way(.writeNote, ["ئەمەم بۆ بنووسە", "ئەمە بنووسە", "ئەمەم بۆ تۆمار بکە", "لای خۆت بینووسە", "لای خۆت بنووسە", "vê yekê binivîse", "ji min re vê binivîse", "ڤێ بنڤیسە"], rest: true, unless: otherThings),
        way(.showNotes, ["چیم نووسیوە", "چیم نووسیبوو", "min çi nivîsandiye", "من چ نڤیسیە"], may: show, unless: otherThings),
        way(.addToList, ["بکڕم", "دەبێت بکڕم", "بیکڕم", "bikirim", "بکڕین"], ["لیست", "lîste"], rest: true),
        way(.showList, ["چی بکڕم", "چی دەبێت بکڕم", "دەبێت چی بکڕم", "پێویستە چی بکڕم", "divê ez çi bikirim", "ez çi bikirim", "چ بکڕم"]),
        way(.goHome, ["دەمەوێت بچمەوە ماڵەوە", "بچمەوە ماڵ", "بگەڕێمەوە ماڵەوە", "ڕێگای ماڵەوە", "vegerim malê", "biçim malê", "ڤەگەڕمە مالێ"]),
        way(.whereAmI, ["ئەم شوێنە کوێیە", "لێرە کوێیە", "نازانم لە چ شوێنێکم", "ez li kîjan derê me", "ev der ku ye", "ئەڤێرە کیرێیە"]),
        way(.setTimer, ["خولەک", "دەقیقە", "دەقە", "سەعات", "deqe", "deqeyan"], ["بۆ بگرە", "ئاگادارم بکەرەوە", "ئاگادارم بکەوە", "min agahdar bike"], rest: true),
        way(.extendTimer, ["دەقەی تر", "خولەکی تر", "دەقیقەی تر", "deqeyên din", "دەقێن دی"], ["تایمەر", "timer", "tîmer"], rest: true),
        way(.timeLeft, ["تایمەر", "tîmer", "demjimêr"], ["کەی تەواو دەبێت", "چەندی ماوە", "کەی لێ دەدات", "kengî diqede", "kengî biqede", "çiqas maye", "چەند ماینە"]),
        way(.nextPrayer, ["بانگ", "نوێژ", "nimêj", "bang", "نڤێژ"], ["کەی دەدات", "کەی دەبێت", "ئێستا کامە", "ya bê", "a din", "یا دی"]),
        way(.qibla, ["ڕووم", "berê xwe", "بەرێ خۆ"], ["نوێژ", "nimêj", "نڤێژێ"], ["لە کوێ", "کوێ", "bidim ku", "بدەمە کیرێ"]),
        way(.waterToday, ["ئاوی ئەمڕۆم", "ئاوم ئەمڕۆ", "ava min a îro", "ئاڤا من یا ئەڤرۆ"], ["چەند بووە", "چەندە", "çend bû", "çiqas bû", "چەند بوو"]),
        way(.drankWater, ["پەرداخێک", "گڵاسێک", "کوپێک", "qedehek", "îskanek", "پەرداخەک"], ["ئاو", "av", "ئاڤ"], ["خواردەوە", "خوارد", "خواردم", "vexwar", "ڤەخوار"]),
        way(.didTakeMedicine, ["دەرمان", "دەرمانەکەم", "حەب", "حەبەکانم", "دەوا", "heb", "hebên xwe", "dermanê xwe"],
            ["بیرم نییە خواردم", "خواردوومە یان نا", "خواردبێتم", "لەبیرم چووە خواردم", "ئایا خوارد", "xwarine an na", "girtine an na"]),
        way(.didTakeMedicine, ["gelo min", "ma min", "ئایا", "ئەرێ من"], ["heb", "hebên xwe", "dermanê xwe", "دەرمانەکەم", "حەبەکانم", "دەرمانێ خۆ"], ["girtine", "xwarine", "xwariye", "xwar", "خوارد", "خواردم", "خوار"]),
        way(.doctorVisit, ["دکتۆر", "پزیشک", "حەکیم", "doktor", "bijîşk"], ["کەی", "کەی دەبێت", "چ ڕۆژێک", "kengî", "kengê"], ["بچمە لای", "نۆرەم", "نۆرەی", "سەردان", "biçim", "wextê min", "herim"]),
        way(.showBloodGroup, ["خوێنم", "xwîna min", "خوینا من"], ["چ جۆرێکە", "کام گرووپە", "چ گرووپێکە", "kîjan grûb e", "çi grûp e", "چ جۆرە"]),
        way(.writeWeight, ["خۆم کێشا", "min xwe kêşa", "min xwe pîva", "من خۆ کێشا"], ["کیلۆ", "kîlo"], rest: true),
        way(.writePressure, ["زەختم پێوا", "پەستانم پێوا", "min tansiyona xwe pîva"], ["بوو", "دەرچوو", "derket", "bû"], rest: true),
        way(.writePulse, ["نەبزم پێوا", "دڵم پێوا", "min nebza xwe pîva"], ["بوو", "bû"], rest: true),
        way(.showDebts, ["کێ", "kî", "کی"], ["قەرزارمە", "قەرزاری منە", "deyndarê min e", "پارەم لایەتی", "قەرزداری منە"]),
        way(.writeSpending, ["خەرجی", "خەرجیم", "xercî", "مەسرەف"], ["هەزار", "دینار", "hezar", "dînar"], rest: true, unless: ["بسڕەوە", "چەندە"]),
        way(.deleteSpending, ["مەسرەفەی", "خەرجییەی", "mesrefa", "xerca"], ["لابە", "لایبە", "بسڕەوە", "rake", "jê bibe"], careful: true, may: last + ["نووسیم", "min nivîsand"]),
        way(.whereThing, ["کلیل", "کلیلەکەم", "چاویلکەکەم", "پاسپۆرتەکەم", "جزدانەکەم", "ناسنامەکەم", "عەساکەم", "mifte", "kilît", "pasaport", "عەینەکەکەم"], ["لە کوێیە", "لە کوێ", "کوا", "نایدۆزمەوە", "خستە کوێ", "دانا لە کوێ", "li ku ye", "li ku", "danî ku", "ها لە کوو", "ها کوو"], rest: true),
        way(.showAddress, ["ماڵم", "ماڵی من", "ماڵمان", "mala min"], ["لە کام گەڕەکە", "کام گەڕەک", "کام کۆڵان", "li kîjan taxê ye", "li kîjan kolanê ye"]),
        way(.listenAgain, ["گوێت لێ نەبوو", "باش تێنەگەیشتی", "تێنەگەیشتی", "te fêm nekir", "te baş nebihîst"], may: again + ["گوێم لێ بگرە", "گوێ بگرە", "guhdarî bike"]),
        way(.showCommands, ["چیت پێ دەکرێت", "دەتوانیت چی بکەیت", "دەتوانی چی بکەیت", "چیم بۆ دەکەیت", "چی دەزانیت بیکەیت", "چی بڵێم", "tu dikarî çi bikî", "çi ji destê te tê", "تو دشێی چ بکەی"]),
        way(.findPhone, ["مۆبایلەکەم", "تەلەفۆنەکەم", "telefona xwe", "telefona min"], ["نادۆزمەوە", "بزر بووە", "ون بووە", "نابینم", "nabînim", "winda bûye", "بەرزەیە"], may: ["دەنگ بکە", "deng derxe"]),
        way(.volume, ["گوێم لێ نییە", "نابیستم", "دەنگت نزمە", "ez nabihîzim", "nabihîzim", "گوهلێ نابم"], may: ["دەنگ", "deng", "بەرز بکەوە", "زیاد بکە", "باش", "baş", "zêde bike"]),
        way(.biggerText, ["نابینم", "وردە", "ez nabînim", "hûr e", "نابینمەوە"], ["گەورەی بکە", "گەورە بکە", "گەورەتر بکە", "mezin bike", "مەزن بکە"], may: ["نووسین", "خەتەکە", "پیتەکان", "nivîs"]),
        way(.darkScreen, ["دۆخی شەو", "moda tarî", "moda şevê"], may: ["دابنێ", "بکەرەوە", "veke", "deyne"]),
        way(.lightScreen, ["دۆخی ڕۆژ", "moda ronî", "moda rojê"], may: ["دابنێ", "بکەرەوە", "veke", "deyne"]),
        way(.freeSpace, ["میمۆری", "جێگا", "شوێن", "hafize"], ["پڕ بووە", "ماوە", "تەواو بووە", "tije bûye", "maye"], may: ["مۆبایلەکەم", "telefonê"]),
        way(.openWeather, ["باران دەبارێت", "ئەمڕۆ ساردە", "ئەمڕۆ گەرمە", "baran dibare", "baran dê bibare", "باران دێ باریت"], may: ["ئەمڕۆ", "سبەی", "îro", "sibê"], unless: weatherTold),
        way(.birthdays, ["لەدایکبوونی کێ", "لەدایکبوونی کێیە", "کێ لەدایک بووە", "rojbûna kê", "ژدایکبوونا کێ"], may: ["ئەم مانگە", "نزیکە", "vê mehê", "ئەم هەفتەیە"]),
        way(.saveCar, ["لێرەم ڕاگرت", "min li vir park kir", "ل ڤێرە پارک کر"], car, may: ["لەبیرت بێت", "ل بیرا تە بیت"]),
        way(.rememberThing, ["دانا", "خستە", "خستمە", "danî", "xist"], ["بیرت بێت", "لەبیرت بێت", "لەبیری مەکە", "bila li bîra te be", "ji bîr neke"], rest: true),
        way(.sendCallMe, ["پەیام", "نامە", "مەسج", "بڵێ", "peyam", "bêje"], ["با زەنگ بدات", "زەنگم بۆ بدات", "تەلەفۆنم بۆ بکاتەوە", "bila li min bigere", "bila li min vegere"], rest: true, careful: true),
        way(.videoCall, ["ڤیدیۆ", "vîdyo"], ["ببینم", "bibînim", "بکەرەوە", "veke"], rest: true, careful: true),
        way(.healthSummary, ["زەخت", "شەکر", "tansiyon"], ["پێکەوە", "هەموویم", "هەمووی", "bi hev re", "hemû"], show),
    ]

    private static func way(_ id: VoiceCommandID, _ slots: [String]..., rest: Bool = false, careful: Bool = false, may: [String] = [], unless: [String] = []) -> CommandSpec {
        let first = groups.lazy.flatMap(\.specs).first { $0.id == id }!
        return CommandSpec(id: id, title: first.title, slots: slots, takesRest: rest, careful: careful, may: may, unless: unless, kurmanji: first.kurmanji)
    }

    /// Telling about the weather is not asking about it.
    private static let weatherTold = ["بوو", "زۆر", "دەباری", "باری", "دوێنێ", "bû", "pir", "duh", "دوهی"]

    /// Anything but a plain note.
    private static let otherThings = list + debt + spending + bloodPressure + sugar + ["کێش", "خەرجی", "ئازار", "ناونیشان", "ژمارە"]

    // MARK: Requests the app had before: `canonical` goes to QuickAnswer, Calling or Reminders

    private static let callTo = ["پەیوەندی بە", "پەیوەندی", "تەلەفۆن بۆ", "تەلەفۆن", "زەنگ بۆ", "زەنگ", "بانگ", "telefonî", "telefon", "bang", "gazî", "تەلەفۆنی", "گازی"]

    /// Family words stay short: in whole sentences «کوڕەکەم» and «کچەکەم» look too much alike.
    private static func callTo(_ title: String, _ person: [String]) -> CommandSpec {
        CommandSpec(id: nil, title: title, slots: [callTo, person], careful: true, may: ["بکە", "بۆ بکە", "لێ بدە", "bike", "گازی بکە"], canonical: title)
    }

    private static let calls: [CommandSpec] = [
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
                    slots: [["یارمەتیم بدە", "یارمەتی", "یارمەتیم بدەن", "فریام کەوە", "فریام کەون", "هاوار", "alîkarî", "alîkariya min bike", "hawar", "هاریکاری", "هاریکاریا من بکە", "هەوار"]],
                    careful: true, canonical: "یارمەتیم بدە"),
    ]

    private static let oldPhone: [CommandSpec] = [
        CommandSpec(id: nil, title: "چراکە هەڵکە",
                    slots: [["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "lampe"],
                            ["هەڵکە", "هەڵبکە", "هەڵیکە", "هەڵبکەیت", "پێ بکە", "داگیرسێنە", "داگیرسێنیت", "بکەرەوە", "vêxe", "pêxe", "veke", "ڤەکە", "هەلکە"]],
                    canonical: "چراکە هەڵکە"),
        CommandSpec(id: nil, title: "چراکە بکوژێنەوە",
                    slots: [["چرا", "لایت", "فلاش", "گڵۆپ", "çira", "fener", "lampe"],
                            ["بکوژێنەوە", "بیکوژێنەوە", "بکوژێنیتەوە", "دابخە", "دایبخە", "vemirîne", "vemirînî", "bitefîne", "ڤەمرینە"]],
                    canonical: "چراکە بکوژێنەوە"),
        CommandSpec(id: nil, title: "شاشەکە ڕووناکتر بکە",
                    slots: [["شاشە", "ڕووناکی", "ڕووناکی شاشە", "ekran", "ronahî", "ڕووناهی"],
                            ["ڕووناکتر بکە", "زیاتر بکە", "زیاد بکە", "ڕووناکتر", "ronîtir bike", "zêde bike", "زێدە بکە"]],
                    canonical: "شاشەکە ڕووناکتر بکە"),
        CommandSpec(id: nil, title: "شاشەکە تاریکتر بکە",
                    slots: [["شاشە", "ڕووناکی", "ڕووناکی شاشە", "ekran", "ronahî", "ڕووناهی"],
                            ["تاریکتر بکە", "کەمتر بکە", "کەم بکە", "تاریکتر", "tarîtir bike", "kêm bike", "کێم بکە"]],
                    canonical: "شاشەکە تاریکتر بکە"),
        CommandSpec(id: nil, title: "پاتری چەندی ماوە؟",
                    slots: [["پاتری", "باتری", "شەحن", "شارژ", "batarya", "şarj"], ["چەندی ماوە", "چەند ماوە", "چەندە", "çiqas maye", "çend e", "چەند مایە", "چەن مەنیە"]],
                    canonical: "پاتری چەندی ماوە"),
    ]

    private static let oldTime: [CommandSpec] = [
        CommandSpec(id: nil, title: "سەعات چەندە؟",
                    slots: [["سەعات", "ئێستا سەعات", "کاتژمێر", "saet", "niha saet", "demjimêr", "سەعەت", "نوکە سەعەت", "ساعەت"], ["چەندە", "چەند", "çend e", "çend", "چەنە"]],
                    canonical: "سەعات چەندە"),
        CommandSpec(id: nil, title: "بەرواری ئەمڕۆ چەندە؟",
                    slots: [["بەروار", "بەرواری ئەمڕۆ", "تاریخ", "dîroka îro", "dîrok", "بەروارێ ئەڤرۆ"], ["چەندە", "چییە", "çi ye", "çend e", "چەنە"]],
                    canonical: "بەرواری ئەمڕۆ چەندە"),
        CommandSpec(id: nil, title: "ئەمڕۆ چ ڕۆژێکە؟", slots: [today, whatDay], canonical: "ئەمڕۆ چ ڕۆژێکە"),
        CommandSpec(id: nil, title: "کاتی بانگ",
                    slots: [prayer, ["کاتی", "کاتەکانی", "کەی", "سەعات چەند", "demên", "wextê", "kengî", "دەمێن", "کەنگی"]], canonical: "کاتی بانگ"),
    ]

    private static let oldReminders: [CommandSpec] = [
        CommandSpec(id: nil, title: "بیرخستنەوەکانم چین؟",
                    slots: [["بیرخستنەوەکان", "بیرخستنەوە", "bîranîn", "bîrxistin", "بیرئینان"],
                            ["چین", "پیشان بدە", "پیشانم بدە", "بخوێنەوە", "çi ne", "nîşan bide", "bixwîne", "چنە", "نیشا من بدە"]],
                    canonical: "بیرخستنەوەکانم چین"),
    ]
}
