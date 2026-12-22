package org.everykurdishvoice.app.ui.calm

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

/**
 * The design the owner chose on 2026-12-22 (.scratch/ui-v3/round-2.html): calm teal on a warm page, red only for Help.
 * `CalmDesignTest` (core) reads the values here and checks that every pair reads at 4.5:1.
 */
class CalmColors(
    val page: Color,
    val card: Color,
    val text: Color,
    val grey: Color,
    /** Icons and small buttons. */
    val link: Color,
    /** The one large button. */
    val main: Color,
    val onMain: Color,
    val stop: Color,
    val onStop: Color,
    val yes: Color,
    val onYes: Color,
    val help: Color,
    val onHelp: Color,
    /** Behind a person's initial. */
    val tone1: Color,
    val tone2: Color,
    /** The sound bars while listening. */
    val bars: Color,
)

private val CalmLight = CalmColors(
    page = Color(0xFFF7F4EE), card = Color(0xFFFFFFFF), text = Color(0xFF15201E), grey = Color(0xFF4A5653), link = Color(0xFF0F5E59),
    main = Color(0xFF0F5E59), onMain = Color(0xFFFFFFFF), stop = Color(0xFFE3B661), onStop = Color(0xFF15201E),
    yes = Color(0xFF1B7237), onYes = Color(0xFFFFFFFF), help = Color(0xFFC4281C), onHelp = Color(0xFFFFFFFF),
    tone1 = Color(0xFFD3E3DF), tone2 = Color(0xFFE9DCC6), bars = Color(0xFFA06F12),
)

private val CalmDark = CalmColors(
    page = Color(0xFF0B1716), card = Color(0xFF17302D), text = Color(0xFFF3F7F6), grey = Color(0xFFB9CBC8), link = Color(0xFFA5DDD6),
    main = Color(0xFF8FD3CA), onMain = Color(0xFF08211F), stop = Color(0xFFE3B661), onStop = Color(0xFF15201E),
    yes = Color(0xFF1B7237), onYes = Color(0xFFFFFFFF), help = Color(0xFFC4281C), onHelp = Color(0xFFFFFFFF),
    tone1 = Color(0xFF24504B), tone2 = Color(0xFF4D4230), bars = Color(0xFFE3B661),
)

/** Follows light and dark as set in the app (`Display`) or on the phone. */
internal val calm: CalmColors @Composable get() = if (isSystemInDarkTheme()) CalmDark else CalmLight
