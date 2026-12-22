package org.everykurdishvoice.app

import android.content.Context
import android.content.res.Configuration
import org.everykurdishvoice.core.screen.TextSize

/** Text size and light or dark, as changed by voice («نووسینەکە گەورەتر بکە»). Applied in [Locales.wrap], so every window follows. */
data class Display(
    /** See [TextSize]. */
    val textStep: Int = 0,
    /** null: as the phone. */
    val dark: Boolean? = null,
) {
    fun save(context: Context) = preferences(context).edit().putInt(STEP, textStep).apply {
        if (dark == null) remove(DARK) else putBoolean(DARK, dark)
    }.apply()

    fun applyTo(config: Configuration) {
        config.fontScale = TextSize.fontScale(textStep, config.fontScale)
        dark?.let {
            val night = if (it) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or night
        }
    }

    companion object {
        private const val STEP = "textStep"
        private const val DARK = "dark"
        private fun preferences(context: Context) = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
        fun load(context: Context) = preferences(context).let { Display(it.getInt(STEP, 0), if (it.contains(DARK)) it.getBoolean(DARK, false) else null) }
    }
}
