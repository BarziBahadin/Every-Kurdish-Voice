package org.everykurdishvoice.app

import android.content.Context
import android.content.res.Configuration
import java.util.Locale

/**
 * Release builds always speak Sorani, whatever the phone's language (many Kurdish phones are set to Arabic
 * or English). Debug builds follow the phone, so English is available for debugging only.
 */
object Locales {
    private val sorani: Locale = Locale.forLanguageTag("ckb")

    fun wrap(base: Context): Context {
        if (BuildConfig.DEBUG) return base
        Locale.setDefault(sorani)
        val config = Configuration(base.resources.configuration).apply { setLocale(sorani); setLayoutDirection(sorani) }
        return base.createConfigurationContext(config)
    }
}
