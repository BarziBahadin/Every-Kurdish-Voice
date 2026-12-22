package org.everykurdishvoice.core.commands

/**
 * Kept in the app, so nothing is looked up. Copied from iOS. The proverbs and riddles are traditional; the stories were written for this app.
 * A draft: not yet read by a native speaker.
 */
internal object Sayings {
    val proverbs = listOf(
        "بەرد لە جێی خۆی سەنگینە.",
        "کەس بە دۆی خۆی ناڵێت ترشە.",
        "دوو شووتی بە دەستێک هەڵناگیرێت.",
        "شێر شێرە، چ ژنە چ مێرە.",
    )
    val proverbsKurmanji = listOf(
        "Şêr şêr e, çi jin e çi mêr e.",
        "Zimanê şîrîn mar ji qulê derdixe.",
        "Dilop dilop gol çêdibe.",
        "Dar li ser koka xwe şîn dibe.",
    )
    /** The question and its answer. */
    val riddles = listOf(
        "ئەو چییە: هەرچەند لێی دەربهێنیت، گەورەتر دەبێت؟" to "چاڵ",
        "ئەو چییە: ددانی هەیە و ناخوات؟" to "شانە",
        "ئەو چییە: هەمیشە دەڕوات و پێی نییە؟" to "ڕووبار",
        "ئەو چییە: هی خۆتە، بەڵام خەڵک زیاتر بەکاری دەهێنن؟" to "ناوەکەت",
        "ئەو چییە: خەڵک وشک دەکاتەوە و خۆی تەڕ دەبێت؟" to "خاولی",
    )
    val riddlesKurmanji = listOf(
        "Ew çi ye: çiqas jê derxî, ewqas mezin dibe?" to "çal",
        "Ew çi ye: diranên wî hene û naxwe?" to "şeh",
        "Ew çi ye: her tim diçe û lingên wî tune ne?" to "çem",
        "Ew çi ye: ya te ye, lê xelk bêtir bi kar tîne?" to "navê te",
        "Ew çi ye: xelkê zuwa dike û xwe şil dike?" to "pêjgîr",
    )
    val stories = listOf(
        "پیاوێکی پیر دار گوێزێکی دەچاند. منداڵێک پێی گوت: باپیرە، تۆ بەری ئەم دارە نابینیت. پیرەکە پێکەنی و گوتی: من گوێزی ئەو دارانەم خواردووە کە خەڵکی پێش من چاندوویانە. ئەمەش بۆ تۆیە.",
        "دوو هاوسێ لەسەر ئاوی جۆگەیەک تووڕە بوون. هاوینێک جۆگەکە وشک بوو. هەردووکیان پێکەوە چوون و کانییەکەیان پاک کردەوە. لەو ڕۆژەوە ئاو بەشی هەردووکیانی دەکرد.",
        "کچێک چرایەکی بچووکی هەبوو. هاوڕێکانی گوتیان: ئەم چرایە زۆر بچووکە. شەوێک ڕێگا تاریک بوو و کەس چرای نەبوو. کچەکە چراکەی هەڵکرد و هەموویان گەیشتنە ماڵەوە.",
    )
    val storiesKurmanji = listOf(
        "Kalekî dara gûzê diçand. Zarokekî jê re got: Bapîro, tu fêkiyê vê darê nabînî. Kal keniya û got: Min gûzên wan daran xwarine ku xelkê berî min çandine. Ev jî ji bo te ye.",
        "Du cîran li ser ava coyekê xeyidîn. Havînekê co zuwa bû. Herdu bi hev re çûn û kanî paqij kirin. Ji wê rojê ve av têra herduyan kir.",
        "Çirayeke piçûk a keçekê hebû. Hevalên wê gotin: Ev çira pir piçûk e. Şevekê rê tarî bû û çiraya kesî tune bû. Keçikê çiraya xwe vêxist û hemû gihîştin malê.",
    )
}
