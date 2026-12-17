# Words to check

One example sentence per command and dialect, for native speakers. **Sorani is a draft for the owner. Kurmanji, Badini, Southern Kurdish and Hawrami were not checked by any native speaker.** Please correct what sounds wrong and fill the blanks: a blank means we weren't sure, so nothing was invented.

All the words the app listens for are in `ios/EveryKurdishVoice/VoiceCommandCatalog.swift`. `catalog/run-tests.sh` reads this table and checks that each sentence reaches its own command, so keep the numbers and columns as they are.

| # | Meaning | Sorani | Kurmanji | Badini | Southern | Hawrami |
|---:|---|---|---|---|---|---|
| 1 | Open WhatsApp | واتساپ بکەرەوە | WhatsApp veke | واتساپ ڤەکە | واتساپ واز بکە | واتساپ کەرەوە |
| 2 | Open the camera | کامێرا بکەرەوە | Kamera veke | کامێرا ڤەکە | کامێرا واز بکە | کامێرا کەرەوە |
| 3 | Take me home | بمبە بۆ ماڵەوە | Min bibe malê | من ببە مال |  |  |
| 4 | Set a timer for 10 minutes | تایمەر بۆ ١٠ خولەک دابنێ | Ji bo 10 deqeyan taymer deyne | تایمەر بۆ ١٠ دەقیقەیان دانە |  | تایمەر پەی ١٠ دەقیقە بنیە |
| 5 | Tell my son I'm fine | بە کوڕەکەم بڵێ من باشم | Ji kurê min re bêje ez baş im | بێژە کوڕێ من ئەز باشم | بۊش خاسم | واچە خاسەنا |
| 6 | Tell him/her to call me | بڵێ با پەیوەندیم پێوە بکات | Bêje bila telefonî min bike | بێژە تەلەفۆنا من بکە |  |  |
| 7 | Say I'm on my way | بڵێ وا لە ڕێگام | Bêje ez di rê de me | بێژە ئەز ل ڕێکێمە |  |  |
| 8 | Ask: where are you? | بپرسە لە کوێی | Bipirse tu li ku yî | پسیار بکە تو ل کیرێی |  |  |
| 9 | Say I need you | بڵێ پێویستم پێتە | Bêje pêwîstiya min bi te heye | بێژە ئەز پێدڤی تەمە |  |  |
| 10 | Send my location | شوێنەکەم بنێرە | Cihê min bişîne | جهێ من بهنێرە |  | یاگێم کیانە |
| 11 | Call again | دووبارە پەیوەندی بکەرەوە | Dîsa telefon bike | دیسا تەلەفۆن بکە |  |  |
| 12 | Make a video call | پەیوەندی ڤیدیۆیی بکە | Bi vîdyoyê telefon bike | ب ڤیدیۆ تەلەفۆن بکە |  |  |
| 13 | Show my family photos | وێنەی خێزانەکەم پیشان بدە | Wêneyên malbatê nîşan bide | وێنێن خێزانێ نیشا من بدە | ئەکس خانەوادە نیشان بە |  |
| 14 | I took my medicine | دەرمانەکەم خوارد | Min dermanê xwe xwar | من دەرمانێ خۆ خوار | دەواکەم خواردم | دەواکەم وارد |
| 15 | Did I take my medicine? | دەرمانم خواردووە؟ | Ma min dermanê xwe xwariye? | ئەرێ من دەرمانێ خۆ خواریە؟ |  |  |
| 16 | Wake me at 7 | سەعات ٧ هەڵمبستێنە | Saet 7 min hişyar bike | سەعەت ٧ من هشیار بکە |  |  |
| 17 | Stop the timer | تایمەرەکە بوەستێنە | Taymer rawestîne | تایمەری ڕاوەستینە |  |  |
| 18 | How long is left? | چەندی ماوە؟ | Çiqas maye? | چەند مایە؟ | چەن مەنیە؟ | چەن مەنەن؟ |
| 19 | What do I have today? | ئەمڕۆ چیم هەیە؟ | Îro çi heye? | ئەڤرۆ من چ هەیە؟ | ئمڕوو چە دێرم؟ | ئارۆ چێشم هەن؟ |
| 20 | When is the next prayer? | بانگی داهاتوو کەیە؟ | Nimêja bê kengî ye? | نڤێژا بهێت کەنگیە؟ |  |  |
| 21 | How long until prayer? | چەند ماوە بۆ بانگ؟ | Çiqas maye ji bo nimêjê? | چەند مایە بۆ نڤێژێ؟ | چەن مەنیە ئڕا ئەزان؟ |  |
| 22 | Where is the qibla? | قیبلە لە کوێیە؟ | Qible li ku ye? | قیبلە ل کیرێیە؟ |  |  |
| 23 | What day is tomorrow? | سبەی چ ڕۆژێکە؟ | Sibê çi roj e? | سوبەهی چ ڕۆژە؟ |  |  |
| 24 | How long until Newroz? | چەند ماوە بۆ نەورۆز؟ | Çiqas maye ji bo Newrozê? | چەند مایە بۆ نەورۆزێ؟ | چەن مەنیە ئڕا نەورۆز؟ | چەن مەنەن پەی نەورۆزی؟ |
| 25 | When is Ramadan? | ڕەمەزان کەیە؟ | Remezan kengî ye? | ڕەمەزان کەنگیە؟ | ڕەمەزان کەیە؟ |  |
| 26 | When is Eid? | جەژن کەیە؟ | Cejn kengî ye? | جەژن کەنگیە؟ | جەژن کەیە؟ |  |
| 27 | Write a note | تێبینییەک بنووسە | Nîşeyekê binivîse | تێبینیەکێ بنڤیسە | یاداشتێگ بنۊس | یاداشتێ بنویسە |
| 28 | Show my notes | تێبینییەکانم پیشان بدە | Nîşeyên min nîşan bide | تێبینیێن من نیشا من بدە | یاداشتەیل نیشان بە | یاداشتەکا نیشان دە |
| 29 | Delete the last note | دوایین تێبینی بسڕەوە | Nîşeya dawî jê bibe | تێبینیا دوماهیێ ژێ ببە | ئاخرین یاداشت پاک بکە |  |
| 30 | Add bread to my list | نان بخەرە لیستەکەم | Nan li lîsteyê zêde bike | نانی ل لیستێ زێدە بکە |  |  |
| 31 | What is on my list? | چی لە لیستەکەمدایە؟ | Çi di lîsteya min de heye? | چ د لیستا من دا هەیە؟ |  |  |
| 32 | Clear my list | لیستەکەم بسڕەوە | Lîsteya min jê bibe | لیستا من ژێ ببە | لیستەگەم پاک بکە |  |
| 33 | Nearest pharmacy | نزیکترین دەرمانخانە | Dermanxaneya herî nêzîk | نێزیکترین دەرمانخانە | نزیکترین داروخانە |  |
| 34 | Nearest hospital | نزیکترین نەخۆشخانە | Nexweşxaneya herî nêzîk | نێزیکترین نەخۆشخانە | نزیکترین بیمارستان |  |
| 35 | Nearest mosque | نزیکترین مزگەوت | Mizgefta herî nêzîk | نێزیکترین مزگەفت | نزیکترین مزگەوت |  |
| 36 | Nearest shop | نزیکترین دوکان | Dikana herî nêzîk | نێزیکترین دوکان | نزیکترین دوکان |  |
| 37 | Nearest petrol station | نزیکترین بەنزینخانە | Benzînxaneya herî nêzîk | نێزیکترین بەنزینخانە | نزیکترین پەمپ بەنزین |  |
| 38 | Where am I? | من لە کوێم؟ | Ez li ku me? | ئەز ل کیرێمە؟ |  |  |
| 39 | Open YouTube | یوتیوب بکەرەوە | YouTube veke | یوتیوب ڤەکە | یوتیوب واز بکە | یوتیوب کەرەوە |
| 40 | Open Facebook | فەیسبووک بکەرەوە | Facebook veke | فەیسبووک ڤەکە | فەیسبووک واز بکە | فەیسبووک کەرەوە |
| 41 | Open Messenger | مەسنجەر بکەرەوە | Messenger veke | مەسنجەر ڤەکە | مەسنجەر واز بکە | مەسنجەر کەرەوە |
| 42 | Open Viber | ڤایبەر بکەرەوە | Viber veke | ڤایبەر ڤەکە | ڤایبەر واز بکە | ڤایبەر کەرەوە |
| 43 | Open Instagram | ئینستاگرام بکەرەوە | Instagram veke | ئینستاگرام ڤەکە | ئینستاگرام واز بکە | ئینستاگرام کەرەوە |
| 44 | Open TikTok | تیکتۆک بکەرەوە | TikTok veke | تیکتۆک ڤەکە | تیکتۆک واز بکە | تیکتۆک کەرەوە |
| 45 | Take a selfie | وێنەی خۆم بگرە | Wêneyê min bikişîne | وێنێ من بگرە |  |  |
| 46 | Is the phone charging? | مۆبایلەکە شەحن دەبێت؟ | Telefon şarj dibe? | مۆبایل شەحن دبیت؟ |  |  |
| 47 | Is there internet? | ئینتەرنێت هەیە؟ | Înternet heye? | ئینتەرنێت هەیە؟ | ئینتەرنێت هەس؟ | ئینتەرنێت هەن؟ |
| 48 | How much space is left? | چەند بۆشایی ماوە؟ | Çiqas cih maye? | چەند جهـ مایە؟ | چەن جا مەنیە؟ |  |
| 49 | Make the text bigger | نووسینەکە گەورەتر بکە | Nivîsê mezintir bike | نڤیسینێ مەزنتر لێ بکە | خەت گەورا بکە |  |
| 50 | Make the text smaller | نووسینەکە بچووکتر بکە | Nivîsê biçûktir bike | نڤیسینێ بچیکتر لێ بکە | خەت بۊچگ بکە |  |
| 51 | Dark screen | شاشەکە ڕەش بکە | Ekranê reş bike | شاشێ ڕەش بکە |  | شاشەکەی سیاو کەرە |
| 52 | Light screen | شاشەکە سپی بکە | Ekranê spî bike | شاشێ سپی بکە | شاشە چەرمگ بکە | شاشەکەی چەرمە کەرە |
| 53 | Copy what I said | قسەکەم کۆپی بکە | Gotina min kopî bike | گۆتنا من کۆپی بکە | قسەگەم کۆپی بکە |  |
| 54 | Share what I said | قسەکەم بنێرە | Gotina min bişîne | گۆتنا من بهنێرە |  |  |
| 55 | Show history | مێژوو پیشان بدە | Dîrokê nîşan bide | مێژوو نیشا من بدە | مێژوو نیشان بە | مێژوو نیشان دە |
| 56 | Say good morning | بڵێ بەیانیت باش | Bêje sibe baş | بێژە سپێدە باش |  |  |
| 57 | Say good night | بڵێ شەوت باش | Bêje şev baş | بێژە شەڤ باش |  |  |
| 58 | Say thank you | بڵێ سوپاس | Bêje spas | بێژە سوپاس | بۊش سپاس | واچە سپاس |
| 59 | Say I arrived | بڵێ گەیشتم | Bêje ez gihîştim | بێژە ئەز گەهشتم | بۊش ڕەسیم |  |
| 60 | Say I'm late | بڵێ دوا دەکەوم | Bêje ez ê dereng werim | بێژە ئەز گیرۆ بووم |  |  |
| 61 | Say come for dinner | بڵێ وەرە بۆ نانی ئێوارە | Bêje were ji bo şîvê | بێژە وەرە بۆ شیڤێ |  |  |
| 62 | Say bring bread | بڵێ نان بهێنە | Bêje nan bîne | بێژە نانی بینە |  | واچە نان بارە |
| 63 | Say bring my medicine | بڵێ دەرمانەکەم بهێنە | Bêje dermanê min bîne | بێژە دەرمانێ من بینە |  | واچە دەواکەم بارە |
| 64 | Say I'm at the doctor | بڵێ لای دکتۆرم | Bêje ez li cem doktor im | بێژە ئەز ل دەڤ دکتۆریمە |  |  |
| 65 | Say I'm not well | بڵێ باش نیم | Bêje ez ne baş im | بێژە ئەز نەساخم | بۊش خاس نیم | واچە خاس نیەنا |
| 66 | Write down my blood pressure | پەستانی خوێنم بنووسە | Tansiyona min binivîse | پەستانا خوینێ بنڤیسە | فشار خوێنم بنۊس |  |
| 67 | Show my blood pressure | پەستانی خوێنم پیشان بدە | Tansiyona min nîşan bide | پەستانا خوینێ نیشا من بدە | فشار خوێنم نیشان بە |  |
| 68 | Write down my sugar | شەکرەکەم بنووسە | Şekirê min binivîse | شەکرا من بنڤیسە | قەندم بنۊس | قەندم بنویسە |
| 69 | Show my sugar | شەکرەکەم پیشان بدە | Şekirê min nîşan bide | شەکرا من نیشا من بدە | قەندم نیشان بە | قەندم نیشان دە |
| 70 | I drank water | ئاوم خواردەوە | Min av vexwar | من ئاڤ ڤەخوار | ئاو خواردم |  |
| 71 | How much water did I drink? | چەند ئاوم خواردووەتەوە؟ | Min çiqas av vexwar? | من چەند ئاڤ ڤەخواریە؟ | چەن ئاو خواردمە؟ |  |
| 72 | When is my doctor's visit? | کەی دکتۆرم هەیە؟ | Randevuya min kengî ye? | کەنگی من دکتۆر هەیە؟ |  |  |
| 73 | What day was yesterday? | دوێنێ چ ڕۆژێک بوو؟ | Duh çi roj bû? | دوهی چ ڕۆژ بوو؟ |  |  |
| 74 | What month is it? | چ مانگێکە؟ | Kîjan meh e? | چ هەیڤە؟ |  |  |
| 75 | What season is it? | چ وەرزێکە؟ | Kîjan demsal e? | کیژ وەرزە؟ |  |  |
| 76 | When is sunrise? | کەی خۆر هەڵدێت؟ | Kengî roj hiltê? | کەنگی ڕۆژ هەلدهێت؟ |  |  |
| 77 | When is sunset? | کەی خۆر ئاوا دەبێت؟ | Kengî roj diçe ava? | کەنگی ڕۆژ ئاڤا دبیت؟ |  |  |
| 78 | What time is it in Germany? | لە ئەڵمانیا سەعات چەندە؟ | Li Almanya saet çend e? | ل ئەلمانیا سەعەت چەندە؟ | لە ئاڵمان ساعەت چەنە؟ | جە ئاڵمان سەعات چەندە؟ |
| 79 | How old am I? | تەمەنم چەندە؟ | Ez çend salî me? | عەمرێ من چەندە؟ | عومرم چەنە؟ |  |
| 80 | How long until Friday? | چەند ماوە بۆ هەینی؟ | Çiqas maye ji bo înî? | چەند مایە بۆ ئەینیێ؟ | چەن مەنیە ئڕا جمعە؟ |  |
| 81 | Start counting time | کات بژمێرە | Dem bijmêre | دەمی بهژمێرە |  |  |
| 82 | Nearest bakery | نزیکترین نانەواخانە | Nanpêjxaneya herî nêzîk | نێزیکترین فڕن | نزیکترین نانەوایی |  |
| 83 | Nearest bank | نزیکترین بانک | Banka herî nêzîk | نێزیکترین بانک | نزیکترین بانک |  |
| 84 | Nearest doctor | نزیکترین دکتۆر | Doktorê herî nêzîk | نێزیکترین نۆژدار | نزیکترین دکتۆر |  |
| 85 | Nearest restaurant | نزیکترین چێشتخانە | Restorana herî nêzîk | نێزیکترین مەتعەم |  |  |
| 86 | Nearest park | نزیکترین پارک | Parka herî nêzîk | نێزیکترین پارک | نزیکترین پارک |  |
| 87 | Take me to Erbil | بمبە بۆ هەولێر | Min bibe Hewlêrê | من ببە هەولێرێ |  |  |
| 88 | Open Telegram | تێلێگرام بکەرەوە | Telegram veke | تێلێگرام ڤەکە | تێلێگرام واز بکە | تێلێگرام کەرەوە |
| 89 | Open Snapchat | سناپچات بکەرەوە | Snapchat veke | سناپچات ڤەکە | سناپچات واز بکە | سناپچات کەرەوە |
| 90 | Search on Google | لە گووگڵ بگەڕێ | Li Google bigere | ل گووگڵ بگەڕە |  |  |
| 91 | Search on YouTube | لە یوتیوب بگەڕێ | Li YouTube bigere | ل یوتیوب بگەڕە |  |  |
| 92 | Enlarge this thing | شتەکەم بۆ گەورە بکە | Vî tiştî mezin bike | ڤی تشتی مەزن بکە | چشتەگە گەورا بکە |  |
| 93 | Where is my phone? | مۆبایلەکەم لە کوێیە؟ | Telefona min li ku ye? | مۆبایلا من ل کیرێیە؟ |  |  |
| 94 | Show big numbers to dial | ژمارەکان پیشان بدە | Hejmaran nîşan bide | ژماران نیشا من بدە | ژمارەیل نیشان بە | ژمارەکا نیشان دە |
| 95 | Show emergency numbers | ژمارەکانی فریاکەوتن پیشان بدە | Hejmarên acîl nîşan bide | ژمارێن هەوارهاتنێ نیشا من بدە |  |  |
| 96 | Listen again | دووبارە گوێ بگرە | Dîsa guhdarî bike | دیسا گوهدار بکە | دووبارە گووش بە |  |
| 97 | Change the dialect | شێوەزار بگۆڕە | Zarava biguherîne | زاراڤی بگوهۆڕە |  |  |
| 98 | Change dollars to dinars | سەد دۆلار بکە بە دینار | 100 dolar çend dînar e? | سەد دۆلار چەند دینارە؟ | سەد دۆلار چەنە؟ |  |
| 99 | Show all commands | هەموو فەرمانەکان پیشان بدە | Hemû fermanan nîşan bide | هەمی فەرمانان نیشا من بدە |  |  |
| 100 | Undo the last thing | پاشگەز بەرەوە | Paşve vegerîne | ڤەگەڕینە |  |  |
