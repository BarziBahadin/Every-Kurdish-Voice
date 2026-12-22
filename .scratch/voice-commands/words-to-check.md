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
| 101 | Say how are you? | بڵێ چۆنی | Bêje tu çawa yî | بێژە تو چەوانی | بۊش چۊنی |  |
| 102 | Ask when are you coming? | بپرسە کەی دێیت | Bipirse tu kengî têyî | پسیار بکە کەنگی دهێی |  |  |
| 103 | Say come to me | بڵێ وەرە بۆ لام | Bêje were cem min | بێژە وەرە دەڤ من |  |  |
| 104 | Say I miss you | بڵێ بیرت دەکەم | Bêje min bêriya te kiriye | بێژە من بێریا تە کریە |  |  |
| 105 | Say happy Eid | بڵێ جەژنت پیرۆز بێت | Bêje cejna te pîroz be | بێژە جەژنا تە پیرۆز بیت |  |  |
| 106 | Say happy Newroz | بڵێ نەورۆزت پیرۆز بێت | Bêje Newroza te pîroz be | بێژە نەورۆزا تە پیرۆز بیت |  |  |
| 107 | Say happy birthday | بڵێ لەدایکبوونت پیرۆز بێت | Bêje rojbûna te pîroz be | بێژە ڕۆژا ژدایکبوونا تە پیرۆز بیت |  |  |
| 108 | Send condolences | بڵێ سەرەخۆشیت لێ دەکەم | Bêje serê te sax be | بێژە سەرێ تە ساخ بیت |  |  |
| 109 | Say get well soon | بڵێ زوو چاک ببیتەوە | Bêje derbasbûyî be | بێژە دەرباسبووی بیت |  |  |
| 110 | Say I'm at home | بڵێ لە ماڵەوەم | Bêje ez li malê me | بێژە ئەز ل مالێمە | بۊش ها لە ماڵم |  |
| 111 | Say I can't talk now | بڵێ ئێستا ناتوانم قسە بکەم | Bêje ez niha nikarim biaxivim | بێژە ئەز نوکە نەشێم باخڤم |  |  |
| 112 | Say I'll call you later | بڵێ دواتر تەلەفۆنت بۆ دەکەم | Bêje ez ê paşê telefonî te bikim | بێژە پاشی دێ تەلەفۆنێ تە کەم |  |  |
| 113 | Say come and pick me up | بڵێ وەرە بەدوامدا | Bêje were min bibe | بێژە وەرە من ببە |  |  |
| 114 | Say bring water | بڵێ ئاو بهێنە | Bêje av bîne | بێژە ئاڤێ بینە |  |  |
| 115 | Nearest dentist | نزیکترین پزیشکی ددان | Doktorê diranan ê herî nêzîk | نێزیکترین دکتۆرێ ددانان |  |  |
| 116 | Nearest glasses shop | نزیکترین چاویلکەفرۆش | Berçavkfiroşê herî nêzîk | نێزیکترین چاڤیلکەفرۆش |  |  |
| 117 | Nearest police station | نزیکترین بنکەی پۆلیس | Polîsxaneya herî nêzîk | نێزیکترین پۆلیسخانە |  |  |
| 118 | Nearest teahouse | نزیکترین چایخانە | Çayxaneya herî nêzîk | نێزیکترین چایخانە | نزیکترین چایخانە |  |
| 119 | Nearest hotel | نزیکترین هوتێل | Otêla herî nêzîk | نێزیکترین ئوتێل | نزیکترین هوتێل |  |
| 120 | Nearest toilet | نزیکترین تەوالێت | Tuwaleta herî nêzîk | نێزیکترین تەوالێت |  |  |
| 121 | Nearest bus station | نزیکترین گەراج | Otogara herî nêzîk | نێزیکترین گەراج |  |  |
| 122 | Nearest butcher | نزیکترین قەسابخانە | Qesabê herî nêzîk | نێزیکترین قەساب | نزیکترین قەسابی |  |
| 123 | Nearest greengrocer | نزیکترین سەوزەفرۆش | Fêkîfiroşê herî nêzîk | نێزیکترین فێقیفرۆش |  |  |
| 124 | Nearest mechanic | نزیکترین فیتەر | Mekanîkê herî nêzîk | نێزیکترین فیتەر | نزیکترین مکانیک |  |
| 125 | Nearest barber | نزیکترین سەرتاشخانە | Berberê herî nêzîk | نێزیکترین سەرتاش |  |  |
| 126 | Nearest money changer | نزیکترین سەڕاف | Sarrafê herî nêzîk | نێزیکترین سەڕاف | نزیکترین سەڕافی |  |
| 127 | My car is here | ئۆتۆمبێلەکەم لێرە دانا | Min erebeya xwe li vir danî | من ترومبێلا خۆ ل ڤێرە دانا |  |  |
| 128 | Where is my car? | ئۆتۆمبێلەکەم لە کوێیە؟ | Erebeya min li ku ye? | ترومبێلا من ل کیرێیە؟ | ماشینەگەم ها لە کوو؟ |  |
| 129 | This is my home | ئێرە وەک ماڵەکەم پاشەکەوت بکە | Vê derê wek mala min tomar bike | ڤێرە وەک مالا من تۆمار بکە |  |  |
| 130 | How is the weather? | کەشوهەوا چۆنە؟ | Hewa çawa ye? | کەشوهەوا چەوانە؟ | هەوا چۊنە؟ |  |
| 131 | Open the calendar | ڕۆژژمێر بکەرەوە | Salnameyê veke | ڕۆژژمێری ڤەکە |  |  |
| 132 | Open Photos | ئەلبوومی وێنەکان بکەرەوە | Albûma wêneyan veke | ئەلبووما وێنان ڤەکە |  |  |
| 133 | Open Music | بەرنامەی گۆرانی بکەرەوە | Muzîkê veke | مووزیکێ ڤەکە | مۊسیقی واز بکە |  |
| 134 | Open Messages | نامەکان بکەرەوە | Peyaman veke | نامەیان ڤەکە |  |  |
| 135 | Open email | ئیمەیڵ بکەرەوە | Emailê veke | ئیمەیلی ڤەکە | ئیمەیل واز بکە |  |
| 136 | Open Google Maps | گووگڵ ماپ بکەرەوە | Google Maps veke | گووگڵ ماپ ڤەکە | گووگڵ مەپ واز بکە |  |
| 137 | Open Google Translate | وەرگێڕی گووگڵ بکەرەوە | Wergêra Google veke | وەرگێڕێ گووگڵ ڤەکە |  |  |
| 138 | Open the internet | ئینتەرنێت بکەرەوە | Înternetê veke | ئینتەرنێتێ ڤەکە | ئینتەرنێت واز بکە |  |
| 139 | How loud is the sound? | دەنگەکە بەرز بکەرەوە | Dengî bilind bike | دەنگی بلند بکە |  |  |
| 140 | Keep the screen on | با شاشەکە هەڵکراو بمێنێتەوە | Bila ekran vekirî bimîne | بلا شاشە ڤەکری بمینیت |  |  |
| 141 | Let the screen turn off | با شاشەکە خۆی بکوژێتەوە | Bila ekran bi xwe vemire | بلا شاشە ب خۆ ڤەمریت |  |  |
| 142 | Normal text size | نووسینەکە ئاسایی بکەرەوە | Nivîsê asayî bike | نڤیسینێ ئاسایی لێ بکە |  |  |
| 143 | Open the settings | ڕێکخستنەکان بکەرەوە | Mîhengan veke | ڕێکخستنان ڤەکە | تەنزیمات واز بکە |  |
| 144 | What day is the day after tomorrow? | دووسبەی چ ڕۆژێکە؟ | Dusibe çi roj e? | دووسبەهی چ ڕۆژە؟ |  |  |
| 145 | What day is 15 March? | ١٥ی ئازار چ ڕۆژێکە؟ | 15ê Adarê çi roj e? | ١٥ی ئازارێ چ ڕۆژە؟ |  |  |
| 146 | Is it day or night? | ئێستا شەوە یان ڕۆژە؟ | Niha şev e an roj e? | نوکە شەڤە یان ڕۆژە؟ |  |  |
| 147 | How long until New Year? | چەند ماوە بۆ سەری ساڵ؟ | Çiqas maye ji bo serê salê? | چەند مایە بۆ سەرێ سالێ؟ |  |  |
| 148 | Save my daughter's birthday, 15 March | لەدایکبوونی کچەکەم بنووسە ١٥ی ئازار | Rojbûna keça min binivîse 15ê Adarê | ڕۆژا ژدایکبوونا کچا من بنڤیسە ١٥ی ئازارێ |  |  |
| 149 | Whose birthday is next? | لەدایکبوونەکان پیشان بدە | Rojbûnan nîşan bide | ڕۆژێن ژدایکبوونێ نیشا من بدە |  |  |
| 150 | When is Eid al-Fitr? | جەژنی ڕەمەزان کەیە؟ | Cejna Remezanê kengî ye? | جەژنا ڕەمەزانێ کەنگیە؟ |  |  |
| 151 | When is Eid al-Adha? | جەژنی قوربان کەیە؟ | Cejna Qurbanê kengî ye? | جەژنا قوربانێ کەنگیە؟ | جەژن قوربان کەیە؟ |  |
| 152 | When is the Prophet's birthday? | مەولوود کەیە؟ | Mewlûd kengî ye? | مەولوود کەنگیە؟ |  |  |
| 153 | When is Ashura? | عاشورا کەیە؟ | Aşûra kengî ye? | عاشورا کەنگیە؟ | عاشورا کەیە؟ |  |
| 154 | When is the Day of Arafah? | ڕۆژی عەرەفە کەیە؟ | Roja Erefê kengî ye? | ڕۆژا عەرەفێ کەنگیە؟ |  |  |
| 155 | When is the Islamic new year? | سەری ساڵی کۆچی کەیە؟ | Serê sala hicrî kengî ye? | سەرێ سالا کۆچی کەنگیە؟ |  |  |
| 156 | When is iftar? | کەی کاتی بەربانگە؟ | Fitar kengî ye? | فتار کەنگیە؟ | ئیفتار کەیە؟ |  |
| 157 | When does suhoor end? | پارشێو تا کەیە؟ | Paşîv heta kengî ye? | پاشیڤ هەتا کەنگیە؟ |  |  |
| 158 | Add 5 minutes to the timer | ٥ خولەک زیاد بکە بۆ تایمەرەکە | 5 deqeyan li taymerê zêde bike | ٥ دەقیقەیان ل تایمەری زێدە بکە |  |  |
| 159 | When is my wake-up alarm? | زەنگی هەستانم بۆ کەیە؟ | Alarma min kengî ye? | زەنگا ڕابوونێ کەنگیە؟ |  |  |
| 160 | Cancel my wake-up alarm | زەنگی هەستان لابە | Alarma min rake | زەنگا ڕابوونێ ڕاکە |  |  |
| 161 | What is 10 percent of 200? | لە سەدا ١٠ی ٢٠٠ دەکاتە چەند؟ | Ji sedî 10 ê 200 dike çend? | ژ سەدێ ١٠ی ٢٠٠ دکەتە چەند؟ |  |  |
| 162 | 20 percent off 50 thousand | لە سەدا ٢٠ داشکاندن لە ٥٠ هەزار چەندە؟ | Ji sedî 20 daxistin ji 50 hezarî çend e? | ژ سەدێ ٢٠ داشکاندن ژ ٥٠ هزار چەندە؟ |  |  |
| 163 | Split 100 thousand between 4 people | ١٠٠ هەزار بەسەر ٤ کەس دابەش بکە | 100 hezarî li 4 kesan parve bike | ١٠٠ هزار ل سەر ٤ کەسان دابەش بکە |  |  |
| 164 | How much zakat on 10 million? | زەکاتی ١٠ ملیۆن چەندە؟ | Zekata 10 mîlyonî çend e? | زەکاتا ١٠ ملیۆنان چەندە؟ | زەکات ١٠ ملیۆن چەنە؟ |  |
| 165 | How many kilometres is 5 miles? | ٥ میل چەند کیلۆمەترە؟ | 5 mîl çend kîlometre ye? | ٥ میل چەند کیلۆمەترە؟ |  |  |
| 166 | How many kilos is 10 pounds? | ١٠ پاوند چەند کیلۆیە؟ | 10 pawnd çend kîlo ye? | ١٠ پاوند چەند کیلۆیە؟ |  |  |
| 167 | How many degrees is 100 Fahrenheit? | ١٠٠ فەهرەنهایت چەند سیلیزییە؟ | 100 Fahrenheit çend Celsius e? | ١٠٠ فەهرەنهایت چەند سیلیزیە؟ |  |  |
| 168 | How many grams is 3 mithqal? | ٣ مسقاڵ چەند گرامە؟ | 3 misqal çend gram e? | ٣ مسقال چەند گرامە؟ |  |  |
| 169 | How many square metres is 2 donum? | ٢ دۆنم چەند مەترە؟ | 2 donim çend metre ye? | ٢ دۆنم چەند مەترە؟ |  |  |
| 170 | Change euros to dinars | سەد یۆرۆ بکە بە دینار | 100 euro çend dînar e? | سەد یۆرۆ چەند دینارە؟ | سەد یۆرۆ چەنە؟ |  |
| 171 | Write down my weight | کێشم بنووسە ٧٠ کیلۆ | Kêşa min binivîse 70 kîlo | کێشا من بنڤیسە ٧٠ کیلۆ | وەزنم بنۊس ٧٠ کیلوو |  |
| 172 | Show my weight | کێشم پیشان بدە | Kêşa min nîşan bide | کێشا من نیشا من بدە | وەزنم نیشان بە |  |
| 173 | Write down my temperature | پلەی گەرمیم بنووسە ٣٧ | Germahiya min binivîse 37 | گەرماتیا من بنڤیسە ٣٧ |  |  |
| 174 | Show my temperature | پلەی گەرمیم پیشان بدە | Germahiya min nîşan bide | گەرماتیا من نیشا من بدە |  |  |
| 175 | Write down my pain | ئازارەکەم بنووسە ئەژنۆم | Êşa min binivîse çoka min | ئێشا من بنڤیسە چۆکا من |  |  |
| 176 | Show my pain notes | ئازارەکانم پیشان بدە | Êşên min nîşan bide | ئێشێن من نیشا من بدە |  |  |
| 177 | Write down my sleep | خەوم بنووسە ٦ سەعات | Xewa min binivîse 6 saet | خەوا من بنڤیسە ٦ سەعەت |  |  |
| 178 | Show my sleep | خەوم پیشان بدە | Xewa min nîşan bide | خەوا من نیشا من بدە | خەوم نیشان بە |  |
| 179 | Write down my steps | هەنگاوەکانم بنووسە ٣ هەزار | Gavên min binivîse 3 hezar | پێنگاڤێن من بنڤیسە ٣ هزار |  |  |
| 180 | Show my steps | هەنگاوەکانم پیشان بدە | Gavên min nîşan bide | پێنگاڤێن من نیشا من بدە |  |  |
| 181 | Write down my pulse | لێدانی دڵم بنووسە ٧٢ | Lêdana dilê min binivîse 72 | لێدانا دلێ من بنڤیسە ٧٢ |  |  |
| 182 | Show my pulse | لێدانی دڵم پیشان بدە | Lêdana dilê min nîşan bide | لێدانا دلێ من نیشا من بدە |  |  |
| 183 | Write down a question for the doctor | پرسیارێک بۆ دکتۆر بنووسە چەند بڕۆم | Pirsekê ji bo doktor binivîse çiqas bimeşim | پسیارەکێ بۆ دکتۆری بنڤیسە |  |  |
| 184 | Show my questions for the doctor | پرسیارەکانی دکتۆر پیشان بدە | Pirsên ji bo doktor nîşan bide | پسیارێن دکتۆری نیشا من بدە |  |  |
| 185 | Write down my blood group | گرووپی خوێنم بنووسە ئۆ پۆزەتیڤ | Koma xwîna min binivîse O pozîtîv | گرووپا خوینا من بنڤیسە |  |  |
| 186 | What is my blood group? | گرووپی خوێنم چییە؟ | Koma xwîna min çi ye? | گرووپا خوینا من چیە؟ |  |  |
| 187 | Show my health notes | تۆمارەکانی تەندروستیم پیشان بدە | Tomarên tenduristiya min nîşan bide | تۆمارێن ساخلەمیا من نیشا من بدە |  |  |
| 188 | Send my health notes | تۆمارەکانی تەندروستیم بنێرە | Tomarên tenduristiya min bişîne | تۆمارێن ساخلەمیا من بهنێرە |  |  |
| 189 | Take bread off my list | نان لە لیستەکەم لابە | Nan ji lîsteyê derxe | نانی ژ لیستێ ڕاکە |  |  |
| 190 | Send my list | لیستەکەم بنێرە | Lîsteya min bişîne | لیستا من بهنێرە |  |  |
| 191 | Read my last note | دوایین تێبینیم بۆ بخوێنەوە | Nîşeya dawî bixwîne | تێبینیا دوماهیێ بخوینە |  |  |
| 192 | Find the note about the key | تێبینی کلیل بدۆزەرەوە | Nîşeya kilîtê bibîne | تێبینیا کلیلێ ببینە |  |  |
| 193 | Send my last note | تێبینییەکەم بنێرە | Nîşeya min bişîne | تێبینیا من بهنێرە |  |  |
| 194 | Delete all my notes | هەموو تێبینییەکانم بسڕەوە | Hemû nîşeyên min jê bibe | هەمی تێبینیێن من ژێ ببە |  |  |
| 195 | Remember: the key is on the table | لەبیرت بێت کلیلەکە لەسەر مێزەکەیە | Bila li bîra te be kilît li ser maseyê ye | ل بیرا تە بیت کلیل ل سەر مێزێیە |  |  |
| 196 | Where did I put the key? | کلیلەکەم لە کوێ دانا؟ | Min kilît li ku danî? | من کلیل ل کیرێ دانا؟ |  |  |
| 197 | Write down a debt | قەرز بنووسە ئازاد ٥٠ هەزار | Deyn binivîse Azad 50 hezar | دەین بنڤیسە ئازاد ٥٠ هزار | قەرز بنۊس ئازاد ٥٠ هەزار |  |
| 198 | Show my debts | قەرزەکان پیشان بدە | Deynan nîşan bide | دەینان نیشا من بدە | قەرزەیل نیشان بە |  |
| 199 | Delete the last debt | دوایین قەرز بسڕەوە | Deynê dawî jê bibe | دەینێ دوماهیێ ژێ ببە |  |  |
| 200 | Write down spending | خەرجی بنووسە ١٠ هەزار بۆ نان | Xercê binivîse 10 hezar ji bo nan | خەرجیێ بنڤیسە ١٠ هزار بۆ نانی | خەرج بنۊس ١٠ هەزار |  |
| 201 | How much did I spend this month? | خەرجی ئەم مانگە چەندە؟ | Xercê vê mehê çiqas e? | خەرجیا ڤێ هەیڤێ چەندە؟ |  |  |
| 202 | Delete the last spending | دوایین خەرجی بسڕەوە | Xercê dawî jê bibe | خەرجیا دوماهیێ ژێ ببە |  |  |
| 203 | Save my own number | ژمارەی خۆم بنووسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ | Hejmara min a xwe binivîse 0750 123 45 67 | ژمارا من یا خۆ بنڤیسە ٠٧٥٠ ١٢٣ ٤٥ ٦٧ |  |  |
| 204 | What is my own number? | ژمارەی خۆم چەندە؟ | Hejmara min a xwe çend e? | ژمارا من یا خۆ چەندە؟ |  |  |
| 205 | Save my address | ناونیشانم بنووسە هەولێر گەڕەکی ئازادی | Navnîşana min binivîse Hewlêr taxa Azadî | ناڤونیشانێ من بنڤیسە دهۆک |  |  |
| 206 | What is my address? | ناونیشانم چییە؟ | Navnîşana min çi ye? | ناڤونیشانێ من چیە؟ |  |  |
| 207 | Who is in my family? | خێزانەکەم کێن؟ | Malbata min kî ne? | مالباتا من کینە؟ |  |  |
| 208 | What is my son's number? | ژمارەی کوڕەکەم چەندە؟ | Hejmara kurê min çend e? | ژمارا کوڕێ من چەندە؟ |  |  |
| 209 | Tell me a proverb | پەندێکم بۆ بڵێ | Gotineke pêşiyan bêje | گۆتنەکا پێشیان بێژە |  |  |
| 210 | Tell me a riddle | مەتەڵێکم بۆ بڵێ | Mamikekê bêje | مامکەکێ بێژە |  |  |
| 211 | What is the answer to the riddle? | وەڵامی مەتەڵەکە چییە؟ | Bersiva mamikê çi ye? | بەرسڤا مامکێ چیە؟ |  |  |
| 212 | Tell me a story | چیرۆکێکم بۆ بگێڕەوە | Çîrokekê bêje | چیرۆکەکێ بێژە |  |  |
| 213 | Roll the dice | زار هەڵبدە | Zaran bavêje | زاران باڤێژە |  |  |
| 214 | Toss a coin | شێر یان خەت | Şêr an xet | شێر یان خەت |  |  |

## Added on 22 December 2026

New button texts and spoken replies from the audit fixes. **No native speaker has checked them.** «…» stands for a name, a time or a note. Every text still to check is marked `needs_review` in `ios/EveryKurdishVoice/Localizable.xcstrings`; the tables below hold only the new ones.

### Sorani

On the screen:

| Meaning | Text |
|---|---|
| Back | گەڕانەوە |
| Cancel reminder | بیسڕەوە |
| Daily | هەموو ڕۆژێک |
| New reminder | بیرخستنەوەی نوێ |
| No reminders scheduled | هیچ بیرخستنەوەیەک نییە |
| Once | یەک جار |
| Reminder | بیرخستنەوە |
| Reminder title | چی بیرت بخەمەوە؟ |
| Repeat | دووبارەبوونەوە |
| Review for voice confirmation | دایبنێ |
| Upcoming | بیرخستنەوەکانی داهاتوو |
| Weekly | هەموو هەفتەیەک |
| When | کەی؟ |
| Home | سەرەتا |
| What can I say? | چی بڵێم؟ |
| Clears the screen. What you said stays in History. | شاشەکە پاک دەکاتەوە. ئەوەی گوتت لە مێژوودا دەمێنێتەوە. |
| Close | داخستن |
| Your phone is here | مۆبایلەکەت لێرەیە |
| Listening · say «برادەر» | گوێ دەگرم · بڵێ «برادەر» |
| Forget where home is | شوێنی ماڵەوە لەبیر بکە |
| Camera picture | وێنەی کامێرا |
| Magnify | گەورەکردن |
| Lamp | چرا |
| Take a photo | وێنە بگرە |
| The camera isn’t working. | کامێرا کار ناکات. |
| No photo was taken. Try again. | وێنەکە نەگیرا. دووبارە هەوڵ بدەوە. |
| To save photos, allow Photos in Settings. | بۆ هەڵگرتنی وێنە، ڕێگە بدە بە وێنەکان لە ڕێکخستنەکان. |
| The photo is saved. | وێنەکە هەڵگیرا. |
| The photo wasn’t saved. | وێنەکە هەڵنەگیرا. |
| No family member is chosen yet. | هێشتا کەسێک لە خێزان دیاری نەکراوە. |
| Delete a digit | سڕینەوە |
| Call | پەیوەندی بکە |
| Audio processing fell behind. Please record again. | مۆبایلەکە پێ ڕانەگەیشت. تکایە دووبارە قسە بکە. |
| Audio device changed. Please record again. | مایکرۆفۆنەکە گۆڕا. تکایە دووبارە قسە بکە. |
| Not listening now (Lock Screen) | ئێستا گوێ ناگرم |

Spoken:

| Meaning | Text |
|---|---|
| Call: shall I call …? | پەیوەندی بە … بکەم؟ |
| Call: shall I call … on WhatsApp? | پەیوەندی بە … بکەم لە واتساپ؟ |
| Help: added after the question when there is an emergency contact | … یان بڵێ ١١٢. |
| Call: calling … | پەیوەندی دەکەم بە … |
| Call: all right, I won't call | باشە، پەیوەندی ناکەم. |
| Call: I didn't understand, no call was made | تێنەگەیشتم، پەیوەندی نەکرا. |
| Call: no call was made | پەیوەندی نەکرا. |
| Call: WhatsApp didn't open, no call was made | واتساپ نەکرایەوە، پەیوەندی نەکرا. |
| Call: allow contacts in Settings | ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان. |
| Call: I didn't find that person | ئەو کەسەم نەدۆزییەوە. |
| Call: which one? | کامیان؟ |
| Locked phone: unlock the phone first | سەرەتا مۆبایلەکە بکەرەوە. |
| Medicine: did you take your medicine now? Shall I write it down? | دەرمانەکەت ئێستا خوارد؟ بینووسم؟ بڵێ بەڵێ. |
| Medicine: written down, you took your medicine at … | نووسیم: … دەرمانت خوارد. |
| Medicine, locked phone: written down | نووسیم. |
| Health notes: shall I delete this? | ئەمە بسڕمەوە: …؟ بڵێ بەڵێ. |
| Health notes: deleted | سڕییەوە. |
| Health notes: there is nothing to delete | هیچ تۆمارێک نییە بۆ سڕینەوە. |
| Health note names: medicine, water, year of birth | تۆماری خواردنی دەرمان، تۆماری ئاو خواردنەوە، ساڵی لەدایکبوون |
| I couldn't read what you wrote. Unlock the phone and try again (the Kurmanji leaves out "unlock the phone") | نەمتوانی نووسراوەکانت بخوێنمەوە. مۆبایلەکە بکەرەوە و دووبارە هەوڵ بدەوە. |
| I forgot where your home is | ماڵەکەتم لەبیر کرد. |
| Hint: I didn't understand what you want. Tap "What can I say?" | تێنەگەیشتم چیت دەوێت. دەست لە «چی بڵێم؟» بدە. |
| I stopped after 29 seconds. If there is more, speak again | دوای بیست و نۆ چرکە وەستام. ئەگەر ماوتە، دووبارە قسە بکە. |
| The speech model didn't load | مۆدێلی دەنگ بار نەبوو. |
| Allow the microphone in Settings | لە ڕێکخستنەکان ڕێگە بە مایکرۆفۆن بدە. |
| Reminder: I didn't fully understand the time. Set it here, or say it again | کاتەکەم بە تەواوی تێنەگەیشت. لێرە دایبنێ، یان دووبارە بیڵێ. |
| Reminder: Locked phone: I didn't understand the time. Say it again with the time | کاتەکەم تێنەگەیشت. دووبارە بیڵێ، لەگەڵ کاتەکەی. بۆ نموونە: بیرم بخەرەوە سەعات نۆ نان بکڕم. |
| Reminder: No room: the phone holds only 64 notifications. Delete a reminder first | جێگە نەما: مۆبایلەکە تەنها ٦٤ ئاگاداری هەڵدەگرێت. دامنەنا. سەرەتا بیرخستنەوەیەک بسڕەوە. |
| Reminder: Locked phone: unlock the phone first | سەرەتا مۆبایلەکە بکەرەوە. |
| Reminder: I couldn't save it. The phone may be full | نەمتوانی پاشەکەوتی بکەم. لەوانەیە مۆبایلەکە پڕ بێت. |
| Reminder: I couldn't save what you said in History. The phone may be full | نەمتوانی قسەکەت لە مێژوودا پاشەکەوت بکەم. لەوانەیە مۆبایلەکە پڕ بێت. |
| Reminder: How long a repeat runs: only 30 times, until … | تەنها ٣٠ جار، تا … |
| Reminder: Yes and no buttons | بەڵێ / نەخێر |
| Reminder: Morning and evening buttons | بەیانی / ئێوارە |
| Family setup: Tap a family word, then choose the contact (shortened: the bin replaced the swipe) | دەست لە وشەیەکی خێزان بدە، پاشان کەسەکە هەڵبژێرە. |
| Contact picker: Search (the field said it in English) | بگەڕێ |

Confirming or correcting the text on the result screen (none checked by a native speaker):

| Meaning | Text |
|---|---|
| Button: This is correct | ئەمە ڕاستە |
| Button in the edit sheet: OK, do it | باشە، بیکە |
| Spoken: OK, I saved your text. This is not a request I know. Tap "What can I say?" | باشە، نووسینەکەم پاشەکەوت کرد. ئەمە داوایەک نییە کە بیزانم. دەست لە «چی بڵێم؟» بدە. |
| Spoken: Before the correction: «the reply it gave then» | پێش ڕاستکردنەوەکە: «…» |

### Kurmanji

On the screen:

| Meaning | Text |
|---|---|
| Back | Vegere |
| Cancel reminder | Jê bibe |
| Daily | Her roj |
| Delete all my data | Hemû daneyên min jê bibe |
| Delete all your data? | Hemû daneyên te werin jêbirin? |
| Delete the damaged copy | Kopiya xerabûyî jê bibe |
| Delete this? | Ev were jêbirin? |
| Everything was deleted. | Hemû hat jêbirin. |
| Health notes | Notên tenduristiyê |
| New reminder | Bîranîna nû |
| No health notes | Notên tenduristiyê tune ne |
| No reminders scheduled | Tu bîranîn tune ne |
| Not everything could be deleted. Try again. | Hemû nehat jêbirin. Dîsa biceribîne. |
| Once | Carekê |
| Reminder | Bîranîn |
| Reminder title | Çi bînim bîra te? |
| Repeat | Dubarekirin |
| Review for voice confirmation | Deyne |
| The family list was damaged. Please link everyone again. The damaged copy is kept on this iPhone. | Lîsteya malbatê xera bûye. Ji kerema xwe her kesî ji nû ve girê bide. Kopiya xerabûyî li ser vê mobîlê hatiye parastin. |
| The speech model is missing from this iPhone. | Modela dengê li ser vê iPhoneê tune ye. |
| This deletes your history, family and emergency contact, name and birth year, notes, lists, health notes, home, reminders, timers, alarms and damaged copies. It can’t be undone. Speech models and settings such as the language stay. | Ev dîrok, malbat û kesê lezgîn, nav û sala jidayikbûnê, not, lîste, notên tenduristiyê, cihê malê, bîranîn, tîmer, alarm û kopiyên xerabûyî jê dibe. Venagere. Modelên axaftinê û mîheng, wek ziman, dimînin. |
| Upcoming | Bîranînên pêş |
| Weekly | Her hefte |
| When | Kengî? |
| Your data | Daneyên te |
| Home | Destpêk |
| What can I say? | Çi bêjim? |
| Clears the screen. What you said stays in History. | Ekranê paqij dike. Tiştên te gotine di dîrokê de dimînin. |
| Close | Bigire |
| Your phone is here | Telefona te li vir e |
| Listening · say «برادەر» | Guhdarî dikim · bêje «bradar» |
| Forget where home is | Cihê malê ji bîr bike |
| Camera picture | Wêneya kamerayê |
| Magnify | Mezinkirin |
| Lamp | Çira |
| Take a photo | Wêne bikişîne |
| The camera isn’t working. | Kamera naxebite. |
| No photo was taken. Try again. | Wêne nehat kişandin. Dîsa biceribîne. |
| To save photos, allow Photos in Settings. | Ji bo tomarkirina wêneyan, di Mîhengan de destûrê bide Wêneyan. |
| The photo is saved. | Wêne hat tomarkirin. |
| The photo wasn’t saved. | Wêne nehat tomarkirin. |
| No family member is chosen yet. | Hîn kesek ji malbatê nehatiye hilbijartin. |
| Delete a digit | Hejmarekê jê bibe |
| Call | Telefon bike |
| Audio processing fell behind. Please record again. | Telefon li pey ma. Ji kerema xwe dîsa biaxive. |
| Audio device changed. Please record again. | Mîkrofon guherî. Ji kerema xwe dîsa biaxive. |
| Not listening now (Lock Screen) | Niha guhdarî nakim |

Spoken:

| Meaning | Text |
|---|---|
| Call: shall I call …? | Telefonî … bikim? |
| Call: shall I call … on WhatsApp? | Telefonî … bikim bi WhatsAppê? |
| Help: added after the question when there is an emergency contact | … An bêje 112. |
| Call: calling … | Ez telefonî … dikim |
| Call: all right, I won't call | Baş e, ez telefon nakim. |
| Call: I didn't understand, no call was made | Min fêm nekir, telefon nehat kirin. |
| Call: no call was made | Telefon nehat kirin. |
| Call: WhatsApp didn't open, no call was made | WhatsApp venebû, telefon nehat kirin. |
| Call: allow contacts in Settings | Di Mîhengan de destûrê bide navan. |
| Call: I didn't find that person | Min ew kes nedît. |
| Call: which one? | Kîjan? |
| Locked phone: unlock the phone first | Pêşî telefonê veke. |
| Medicine: did you take your medicine now? Shall I write it down? | Te dermanê xwe niha xwar? Binivîsim? Bêje erê. |
| Medicine: written down, you took your medicine at … | Min nivîsî: te … derman xwar. |
| Medicine, locked phone: written down | Min nivîsî. |
| Health notes: shall I delete this? | Vê jê bibim: …? Bêje erê. |
| Health notes: deleted | Min jê bir. |
| Health notes: there is nothing to delete | Tu tomar tune ye. |
| Health note names: medicine, water, year of birth | tomara derman, tomara avê, sala jidayikbûnê |
| I couldn't read what you wrote. Unlock the phone and try again (the Kurmanji leaves out "unlock the phone") | Min nikarî tomarên te bixwînim. Dîsa biceribîne. |
| I forgot where your home is | Min mala te ji bîr kir. |
| Hint: I didn't understand what you want. Tap "What can I say?" | Min fêm nekir tu çi dixwazî. «Çi bêjim?» bitikîne. |
| I stopped after 29 seconds. If there is more, speak again | Piştî bîst û neh çirkeyan min rawestand. Heke hîn heye, dîsa biaxive. |
| The speech model didn't load | Modela deng nehat barkirin. |
| Allow the microphone in Settings | Di Mîhengan de destûrê bide mîkrofonê. |
| Reminder: I didn't fully understand the time. Set it here, or say it again | Min dem baş fêm nekir. Li vir deyne, an dîsa bêje. |
| Reminder: Locked phone: I didn't understand the time. Say it again with the time | Min dem fêm nekir. Dîsa bêje, bi demê re. Mînak: bîne bîra min saet neh nan bikirim. |
| Reminder: No room: the phone holds only 64 notifications. Delete a reminder first | Cih nema: telefon tenê 64 agahdariyan digire. Min ew danenî. Pêşî bîranînekê jê bibe. |
| Reminder: Locked phone: unlock the phone first | Pêşî telefonê veke. |
| Reminder: I couldn't save it. The phone may be full | Min nikarî tomar bikim. Dibe ku telefon tijî be. |
| Reminder: I couldn't save what you said in History. The phone may be full | Min nikarî gotina te di dîrokê de tomar bikim. Dibe ku telefon tijî be. |
| Reminder: How long a repeat runs: only 30 times, until … | tenê 30 caran, heta … |
| Reminder: Yes and no buttons | Erê / Na |
| Reminder: Morning and evening buttons | Sibehê / Êvarê |
| Family setup: Tap a family word, then choose the contact (shortened: the bin replaced the swipe) | Peyveke malbatê bitikîne, paşê kesî hilbijêre. |
| Contact picker: Search (the field said it in English) | Bigere |

Confirming or correcting the text on the result screen (none checked by a native speaker):

| Meaning | Text |
|---|---|
| Button: This is correct | Ev rast e |
| Button in the edit sheet: OK, do it | Baş e, bike |
| Spoken: OK, I saved your text. This is not a request I know. Tap "What can I say?" | Baş e, min nivîs tomar kir. Ev ne daxwazek e ku ez dizanim. «Çi bêjim?» bitikîne. |
| Spoken: Before the correction: «the reply it gave then» | Berî rastkirinê: «…» |

The Kurmanji command names on the buttons are new too: `VoiceCommandCatalog.swift`. So are the Kurmanji lines of the permission questions: `Info.plist`.

### Badini

Badini users see the Kurmanji screens and hear these reminder replies. Calls and commands have no Badini replies yet.

| Meaning | Text |
|---|---|
| Reminder: I didn't fully understand the time. Set it here, or say it again | من دەم باش تێنەگەهشت. ل ڤێرە دانە، یان دیسا بێژە. |
| Reminder: Locked phone: I didn't understand the time. Say it again with the time | من دەم تێنەگەهشت. دیسا بێژە، دگەل دەمی. بۆ نموونە: بینە بیرا من سەعەت نەه نانی بکڕم. |
| Reminder: No room: the phone holds only 64 notifications. Delete a reminder first | جهـ نەما: مۆبایل بتنێ ٦٤ ئاگەهداریان دگریت. من نەدانا. ئێکەم بیرئینانەکێ ژێ ببە. |
| Reminder: Locked phone: unlock the phone first | ئێکەم مۆبایلێ ڤەکە. |
| Reminder: I couldn't save it. The phone may be full | من نەشیا پاشکەفت بکەم. دبیت مۆبایل تژی بیت. |
| Reminder: I couldn't save what you said in History. The phone may be full | من نەشیا ئاخفتنا تە د دیرۆکێ دا پاشکەفت بکەم. دبیت مۆبایل تژی بیت. |
| Reminder: How long a repeat runs: only 30 times, until … | بتنێ ٣٠ جاران، هەتا … |
| Reminder: Yes and no buttons | ئەرێ / نەخێر |
| Reminder: Morning and evening buttons | سپێدێ / ئێڤارێ |

### Southern Kurdish and Hawrami

Every new text is a copy of the Sorani one. A native speaker needs to give the real words, starting with the ones people meet most: Home, "What can I say?", "Delete all my data" and the call and Help questions. There are no Hawrami words for Help yet.

### Family list (22 December 2026)

| Meaning | Sorani | Kurmanji |
|---|---|---|
| Remove all family members | هەموو ئەندامانی خێزان لاببە | Hemû endamên malbatê rake |
| Remove all family members? | هەموو ئەندامانی خێزان لاببرێن؟ | Hemû endamên malbatê bên rakirin? |
| Your emergency contact and your phone's contacts stay | کەسی فریاکەوتن و ناوەکانی ناو مۆبایلەکەت دەمێننەوە. | Kesê acîl û navên di telefona te de dimînin. |

### Text size and button size in Settings (22 December 2026)

The last six are the steps of the button slider, read by VoiceOver.

| Meaning | Sorani | Kurmanji |
|---|---|---|
| Text size | قەبارەی نووسین | Mezinahiya nivîsê |
| Button size | قەبارەی دوگمەکان | Mezinahiya bişkokan |
| Very small | زۆر بچووک | Pir biçûk |
| Small | بچووک | Biçûk |
| Normal | ئاسایی | Asayî |
| Large | گەورە | Mezin |
| Very large | زۆر گەورە | Pir mezin |
| Largest | گەورەترین | Herî mezin |
