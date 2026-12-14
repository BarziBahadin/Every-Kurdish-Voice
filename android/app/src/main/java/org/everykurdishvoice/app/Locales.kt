package org.everykurdishvoice.app

import android.content.Context
import android.content.res.Configuration
import org.everykurdishvoice.core.KurdishVariety
import java.util.Locale

/**
 * The interface follows the variety chosen in Settings (Sorani by default), whatever the phone's language:
 * many Kurdish phones are set to Arabic or English. Sorani, Southern and Hawrami run right to left, Kurmanji
 * left to right. Debug builds with nothing chosen follow the phone, so English is there for debugging only.
 */
object Locales {
    private const val PREFS = "settings"
    private const val KEY = "variety"

    fun saved(context: Context): KurdishVariety? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)?.let(KurdishVariety::of)

    fun save(context: Context, variety: KurdishVariety) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, variety.name.lowercase()).apply()
    }

    fun wrap(base: Context): Context {
        val variety = saved(base) ?: if (BuildConfig.DEBUG) return base else KurdishVariety.SORANI
        // shortcut: Southern and Hawrami have no own strings yet, so they read the Sorani ones (same script, RTL).
        val locale = Locale.forLanguageTag(if (variety.code == "kmr") "kmr" else "ckb")
        Locale.setDefault(locale)
        val config = Configuration(base.resources.configuration).apply { setLocale(locale); setLayoutDirection(locale) }
        return base.createConfigurationContext(config)
    }
}
