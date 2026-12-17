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
        val config = Configuration(base.resources.configuration)
        Display.load(base).applyTo(config)
        val variety = saved(base) ?: if (BuildConfig.DEBUG) return base.createConfigurationContext(config) else KurdishVariety.SORANI
        val locale = Locale.forLanguageTag(variety.code)
        Locale.setDefault(locale)
        // Direction set from the variety, not left to the phone's locale data, which may not know sdh or hac.
        val direction = if (variety.rtl) Locale.forLanguageTag("ar") else Locale.ENGLISH
        config.setLocale(locale)
        config.setLayoutDirection(direction)
        return base.createConfigurationContext(config)
    }
}
