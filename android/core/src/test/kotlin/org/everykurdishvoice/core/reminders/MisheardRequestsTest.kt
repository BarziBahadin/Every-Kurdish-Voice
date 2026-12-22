package org.everykurdishvoice.core.reminders

import org.everykurdishvoice.core.answers.QuickAnswer
import org.everykurdishvoice.core.calling.CallMatcher
import org.everykurdishvoice.core.commands.CommandCatalog
import org.everykurdishvoice.core.commands.CommandMatcher
import org.everykurdishvoice.core.commands.CommandResult
import org.everykurdishvoice.core.commands.asWritten
import org.everykurdishvoice.core.commands.callingFirst
import org.everykurdishvoice.core.commands.commandsFirst
import org.junit.jupiter.api.Test
import java.time.ZoneId
import java.time.ZonedDateTime
import kotlin.test.assertTrue

/**
 * Port of "Misheard "remind me" and clock words" in `.scratch/voice-commands/real/main.swift` (iOS d81060f, 22 Dec 2026).
 * Written for these rules, not taken from recordings. Thursday 17 Dec 2026, 13:20.
 */
class MisheardRequestsTest {
    private val zone = ZoneId.of("Asia/Baghdad")
    private val now = ZonedDateTime.of(2026, 12, 17, 13, 20, 0, 0, zone)
    private val matcher = CommandMatcher(CommandCatalog.all)
    private val answers = QuickAnswer(battery = { 50 })
    private val answered = { s: String -> answers.peek(s, now) != null }
    private val failures = mutableListOf<String>()
    private fun check(ok: Boolean, what: String) { if (!ok) failures += what }
    private fun done() = assertTrue(failures.isEmpty(), "${failures.size} failed:\n" + failures.joinToString("\n"))

    private fun asked(said: String): String {
        val r = ReminderParser.parse(SpokenTime.repair(said), now) ?: return "nothing"
        val date = r.date?.atZone(zone) ?: return "asks"
        return "${date.dayOfMonth}. ${date.hour}:${"%02d".format(date.minute)} ${r.title}"
    }

    /** What the app does, in the order of iOS `DictationSession.handle`: a reminder as in [asked], or who else gets it. */
    private fun acts(said: String, confirmed: Boolean = false): String {
        val text = if (confirmed) asWritten(said, matcher.match(said), now) else SpokenTime.repair(said)
        if (CallMatcher.asksForHelp(text)) return if (callingFirst(text, false, now, answered)) "help" else "help lost"
        val found = matcher.match(text)
        if (commandsFirst(text, found, waiting = false, now = now, answered = answered)) {
            return "command " + if (found is CommandResult.Run) "run ${found.match.spec.title}" else found.toString()
        }
        if (callingFirst(text, false, now, answered) && CallMatcher.isCall(text)) return "call"
        return when {
            ReminderCommand.parse(text) != null -> "reminders"
            ReminderParser.parse(text, now) != null -> asked(text)
            answered(text) -> "answer"
            else -> "nothing"
        }
    }

    @Test fun `misheard remind me and clock words`() {
        for ((s, want) in listOf(
            // "Remind me", split, joined or with wrong letters. It wins over the call or command in the task.
            "بیرم بە خەرەوە سەعات شەش قاوەکە دابنێم" to "17. 18:00 قاوەکە دابنێم",
            "بیرم بەخەرۆ سەعات دوو تەلەفۆن بۆ خوشکم بکەم" to "17. 14:00 تەلەفۆن بۆ خوشکم بکەم",
            "بیرمبخەرەوە سەعات سێ پەیوەندی بە براکەم بکەم" to "17. 15:00 پەیوەندی بە براکەم بکەم",
            "بیرم بخە رەوە سەعات حەوت زەنگ بۆ کچەکەم لێ بدەم" to "17. 19:00 زەنگ بۆ کچەکەم لێ بدەم",
            "بی رم بخەرەوە دوای پازدە خولەک فڕنەکە بکوژێنمەوە" to "17. 13:35 فڕنەکە بکوژێنمەوە",
            "یادم بە خەرەوە سەعات هەشت واتساپ بکەمەوە" to "17. 20:00 واتساپ بکەمەوە",
            "ئاگادارم بکە رەوە سەعات چوار دەرگاکە دابخەم" to "17. 16:00 دەرگاکە دابخەم",
            "سەعات حەوتی ئێوارەبیرم بخەرەوە گوڵەکان ئاو بدەم" to "17. 19:00 گوڵەکان ئاو بدەم",
            "سبەی سەعات نۆ بیرم بخەرەوەکراسەکەم بشۆم" to "18. 9:00 کراسەکەم بشۆم",
            "Bîn e bîra min saet çar gazî bavê xwe bikim" to "17. 16:00 gazî bavê xwe bikim",
            "Bînebîra min saet du telefonî xwişka xwe bikim" to "17. 14:00 telefonî xwişka xwe bikim",
            "Bîne bî ra min piştî bîst deqeyan firnê vemirînim" to "17. 13:40 firnê vemirînim",
            "Bîne bîramin saet neh deriyê malê bigirim" to "17. 21:00 deriyê malê bigirim",
            "Bêna bîra min saet şeş şîvê çêkim" to "17. 18:00 şîvê çêkim",
            "Saet heft bîra min bê ne telefonî kurê xwe bikim" to "17. 19:00 telefonî kurê xwe bikim",
            "بیرم بۆ خەرۆ سەعات شەش زەنگ بۆ براکەم لێ بدەم" to "17. 18:00 زەنگ بۆ براکەم لێ بدەم",
            "دوای سی خولەک بی رەم خەرەوە جلەکان دەربهێنم" to "17. 13:50 جلەکان دەربهێنم",
            "Bêyine bîra min saet çar gazî xwişka xwe bikim" to "17. 16:00 gazî xwişka xwe bikim",
            "Bêyî ne bîra min piştî bîst deqeyan çayê vexwim" to "17. 13:40 çayê vexwim",
            // «سەعات», "saet"
            "بیرم بخەرەوە سەهات شەش قاوە لێ بنێم" to "17. 18:00 قاوە لێ بنێم",
            "بیرم بخەرەوە ساعت سێ جلەکان بشۆم" to "17. 15:00 جلەکان بشۆم",
            "Bîne bîra min set neh kulîlkan av bidim" to "17. 21:00 kulîlkan av bidim",
            "Bîne bîra min seat du sifreyê deynim" to "17. 14:00 sifreyê deynim",
            // Half and quarter hours
            "بیرم بخەرەوە سەعات حەوتوونیو چا لێ بنێم" to "17. 19:30 چا لێ بنێم",
            "بیرم بخەرەوە سەعات پێنجو چارەک پیاسە بکەم" to "17. 17:15 پیاسە بکەم",
            "بیرم بخەرەوە سەعات شەش و نی و گوڵەکان ئاو بدەم" to "17. 18:30 گوڵەکان ئاو بدەم",
            "بیرم بخەرەوە سەعات دوو و چارە ک پەنجەرەکە دابخەم" to "17. 14:15 پەنجەرەکە دابخەم",
            "بیرم بخەرەوە سەعات سێ و چارک حەبەکەم بخۆم" to "17. 15:15 حەبەکەم بخۆم",
            "Bîne bîra min saet heft û çarek hebê xwe bixwim" to "17. 19:15 hebê xwe bixwim",
            "Bîne bîra min saet pênc û nîw biçim bazarê" to "17. 17:30 biçim bazarê",
            "Bîne bîra min saet şeş ûnîv biçim mizgeftê" to "17. 18:30 biçim mizgeftê",
            "Bîne bîra min saet du û nîvsêvekê bixwim" to "17. 14:30 sêvekê bixwim",
            "Bîne bîra min saet neh kêm çarek radyoyê vekim" to "17. 20:45 radyoyê vekim",
            "Bîne bîra min saet 17 û çarek hebê xwe bixwim" to "17. 17:15 hebê xwe bixwim",
            "بیرم بخەرەوە سەهات حەوتوونی و پیاسە بکەم" to "17. 19:30 پیاسە بکەم",
            "Bîne bîra min ser du û nîvkulîlkan av bidim" to "17. 14:30 kulîlkan av bidim",
            // Lengths of time
            "بیرم بخەرەوە دوای نێو سەعات برنجەکە دابگرم" to "17. 13:50 برنجەکە دابگرم",
            "بیرم بخەرەوە دوای بیست خو لەک برنجەکە دابگرم" to "17. 13:40 برنجەکە دابگرم",
            "Bîne bîra min piştî bîst deqe yan nên derxim" to "17. 13:40 nên derxim",
            "Bîne bîra min piştî panzdeh de qe yan nên derxim" to "17. 13:35 nên derxim",
            "Bîne bîra min piştî sê sae tan cilan bişom" to "17. 16:20 cilan bişom",
            "Bîne bîra min piştî nîv sa et cilan bişom" to "17. 13:50 cilan bişom",
            "Bîne bîra min piştî sê saetan cilan bişom" to "17. 16:20 cilan bişom",
            "بیرم بخەرەوە سەعات هەشت و نیو و گوڵەکان ئاو بدەم" to "17. 20:30 گوڵەکان ئاو بدەم",
            // Not certain: ask, never set.
            "بیرم بخەرەوە سەعات هەشت و نیو یان نۆ دەرمان بخۆم" to "asks",
            "Bîne bîra min piştî deh deqe yan panzdeh deqe derman bixwim" to "asks",
            "بیرم بخەرەوە سەعات سێ و ناو ماڵ پاک بکەمەوە" to "17. 15:00 ناو ماڵ پاک بکەمەوە",
            "بیرم بخەرەوە سەعات شەش نیو حەب بخۆم" to "asks", // 6:30, or half a pill at 6?
            "بیرم بخەرەوە سەعاتە حەبەکەم بخۆم" to "asks", // the number is lost
            "بیرم بەخەرۆ سەعات گڵۆپ تەلەفۆن بۆ خوشکم بکەم" to "asks",
            "بیرم بخەرەوە سەعات شەش و چالاک حەب بخۆم" to "asks",
            "Bîne bîra min saet nan bixwim" to "asks",
            "Bîne bîra min ser du kursiyan rûnim" to "asks", // on two chairs
            "Bîne bîra min sed dolarî bidim Azad" to "asks",
            "Bîne bîra min saet şeş û çarik hebê xwe bixwim" to "asks",
            // The task keeps its words.
            "بیرم بخەرەوە سەعات نۆ و نان بکڕم" to "17. 21:00 نان بکڕم",
            "Bîne bîra min saet neh sed û pênc dolaran bidim" to "asks",
            "Bîne bîra min saet neh û nîvişk bikirim" to "17. 21:00 û nîvişk bikirim",
            "Bîne bîra min saet neh û çayek çêkim" to "17. 21:00 û çayek çêkim",
        )) { val got = acts(s); check(got == want, "«$s» want $want, got $got") }

        // Text the person confirmed with «ئەمە ڕاستە» is no call either.
        val confirmed = acts("بیرم بەخەرۆ سەعات دوو تەلەفۆن بۆ خوشکم بکەم", confirmed = true)
        check(confirmed == "17. 14:00 تەلەفۆن بۆ خوشکم بکەم", "confirmed: $confirmed")
        // Without the repair, a near quarter past gives no time either.
        check(ReminderParser.parse("bîne bîra min saet heft û çarek nan bixwim", now)?.date == null, "a near quarter asks")
        done()
    }

    @Test fun `I thought, I remembered, don't remind me and my brother are no reminder`() {
        for (s in listOf(
            "بیرم کردەوە سەعات پێنج بچم بۆ بازاڕ", "بیرم لێ کردەوە سەعات شەش", "بیرم هاتەوە سەعات شەش میوانمان هەیە", "بیرم کەوتەوە سەعات حەوت دەرمان بخۆم",
            "بیرم دەکەوێتەوە سەعات هەشت هاتن", "بیری خستمەوە سەعات نۆ بچم", "بیرم خستەوە سەعات نۆ بێت", "لەبیرم چوو سەعات حەوت دەرمان بخۆم", "بیرم دەخاتەوە هەموو ڕۆژێک سەعات پێنج",
            "بیرم مەخەرەوە سەعات پێنج دەرمان بخۆم", "بیرم مە خەرەوە سەعات پێنج", "بیرم مەخەرەوە دە خولەکی تر", "سەعات سێ بیرم نەخەرەوە نان بکڕم", "دوای دە خولەک بیرم مەخەرەوە", "بیرم چووەوە سەعات دوو", "سەعات نۆ کوڕم بخەوە", "سەعات دە سەرم بخەوە",
            "Hate bîra min saet heşt mêvan tên", "Anî bîra min ku saet pênc e", "Neyne bîra min saet pênc", "Mebîne bîra min saet pênc", "Piştî deh deqeyan mebîne bîra min", "Ji kerema xwe neyne bîra min saet du", "Tê bîra min saet şeş bû", "Ew tîne bîra min saet şeş",
            "Dîne bîra min her roj saet neh", "Bîne ber min saet şeş", "Bîne mala min saet şeş", "Birayê min saet heft hat", "Bide birayê min saet pênc", "Ez û birayê min saet çar çûn",
        )) { val got = acts(s); check(!got.first().isDigit() && got != "asks", "not a reminder: «$s» → $got") }
        done()
    }

    /**
     * Known gap, the same on iOS and left on purpose (owner, 2026-12-22): a cry beside a clear "remind me" only sets the reminder.
     * Beside a misheard Sorani "remind me" the cry still asks for Help, because the repair never rewrites it.
     */
    @Test fun `a cry beside remind me does what iOS does, and helping someone is a task`() {
        for (s in listOf(
            "فریام کەون بیرم بخەرەوە سەعات پێنج دەرمان بخۆم", "یارمەتیم بدەن بیرم بخەرەوە سەعات شەش", "کەوتووم بیرم بخەرەوە سەعات حەوت دەرمان بخۆم", "بیرم بخەرەوە سەعات پێنج دەرمان بخۆم فریام کەون",
            "Hawar bîne bîra min saet pênc derman bixwim", "Ez ketim bîne bîra min saet heft", "Alîkarî bîne bîra min saet şeş", "Hawar bêne bîra min saet pênc derman bixwim", "Ez ketim bêyî ne bîra min saet heft",
        )) { val got = acts(s); check(got.startsWith("17. "), "only a reminder, as on iOS: «$s» → $got") }
        for (s in listOf("فریام کەون بیرم بۆ خەرۆ سەعات پێنج دەرمان بخۆم", "یارمەتیم بدەن بیرم بە خەرەوە سەعات شەش", "کەوتووم بی رم بخەرەوە سەعات حەوت دەرمان بخۆم")) {
            check(SpokenTime.repair(s) == s, "a cry is never rewritten: «$s»")
            val got = acts(s); check(got == "help", "Help before a misheard reminder: «$s» → $got")
        }
        for (s in listOf("بیرم بخەرەوە سەعات پێنج یارمەتی دایکم بدەم", "Bîne bîra min saet pênc alîkariya diya xwe bikim")) {
            val got = acts(s); check(got.startsWith("17. 17:00"), "a task: «$s» → $got")
        }
        for (s in listOf("پەیوەندی بە براکەم بکە", "تەلەفۆن بۆ دایکم بکە", "زەنگ بۆ بێریڤان لێ بدە", "ئێستا سەعات پێنجە تەلەفۆن بۆ کوڕەکەم بکە", "Telefonî birayê min bike", "Gazî birayê min bike")) {
            val got = acts(s); check(got == "call" || got.startsWith("command run پەیوەندی"), "a call: «$s» → $got")
        }
        done()
    }
}
