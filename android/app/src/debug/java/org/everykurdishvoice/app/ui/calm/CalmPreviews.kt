package org.everykurdishvoice.app.ui.calm

import android.content.res.Configuration.UI_MODE_NIGHT_YES
import androidx.compose.runtime.Composable
import androidx.compose.ui.tooling.preview.Preview
import org.everykurdishvoice.core.calling.Person

// Compare with .scratch/ui-v3/round-2.png in Android Studio's preview pane. Debug builds only; the people are made up.

private const val SIZE = "spec:width=402dp,height=874dp"
@Preview(name = "Sorani", locale = "b+ckb+Arab", device = SIZE)
@Preview(name = "Dark", locale = "b+ckb+Arab", device = SIZE, uiMode = UI_MODE_NIGHT_YES)
@Preview(name = "Largest text", locale = "b+ckb+Arab", device = SIZE, fontScale = 2f)
@Preview(name = "Small phone, Kurmanji", locale = "b+kmr", device = "spec:width=320dp,height=640dp", fontScale = 2f)
private annotation class Looks

private val mother = Person("دایکم", "1")
private const val SAID = "بیرم بخەرەوە سەعات ٥ دەرمانەکەم بخۆم"

@Composable
private fun Page(home: Boolean = false, page: @Composable () -> Unit) = CalmFrame({}, {}, if (home) null else ({}), page = page)

@Looks @Composable
private fun Home() = Page(home = true) {
    HomeScreen("دەرمانەکەم بخۆم، سەعات ٥ی ئێوارە", listOf(mother, Person("باوکم", "2")), { null }, null, {}, {}, {}, {}, {}, {}, {})
}

@Looks @Composable
private fun Family() = Page { FamilyScreen(listOf(mother, Person("باوکم", "2"), Person("کوڕەکەم", "3")), { null }, {}, {}, {}, {}) }

@Looks @Composable
private fun Listening() = Page { ListeningScreen(SAID) {} }

@Looks @Composable
private fun Check() = Page { CheckScreen(SAID, false, {}, {}, {}, {}, {}, {}, {}) }

@Looks @Composable
private fun Editing() = Page { EditScreen(SAID, false, listOf("بیرخستنەوە: «نان بکڕە»، ئەمڕۆ سەعات ٥ی ئێوارە"), {}, {}, {}) }

@Looks @Composable
private fun Question() = Page { QuestionScreen("پەیوەندی بە دایکم بکەم؟", "بەڵێ", "نەخێر", mother, true, { null }, "", false, "", {}, {}, {}, {}) }

@Looks @Composable
private fun Done() = Page { DoneScreen("باشە، لە بیرم دەبێت. دەرمانەکەم بخۆم، سەعات ٥ی ئێوارە", true, SAID, false, "", {}, {}, {}, null, {}, {}, {}) }

@Looks @Composable
private fun StillThere() = Page {
    DoneScreen("باشە، لە بیرم دەبێت. دەرمانەکەم بخۆم، سەعات ٦ی ئێوارە", true, SAID, false, "بیرخستنەوەی پێشوو هێشتا ماوە: دەرمانەکەم بخۆم، سەعات ٥ی ئێوارە", {}, {}, {}, null, {}, {}, {})
}

@Looks @Composable
private fun Tapped() = Page { ReminderScreen("بیرخستنەوە: «نان بکڕە»، ئەمڕۆ سەعات ٥ی ئێوارە", "", {}, {}, {}) }

@Looks @Composable
private fun NotUnderstood() = Page { NotUnderstoodScreen("ببورە، تێنەگەیشتم.", SAID, false, "", {}, {}, {}, {}, {}, {}, {}, {}, {}) }
