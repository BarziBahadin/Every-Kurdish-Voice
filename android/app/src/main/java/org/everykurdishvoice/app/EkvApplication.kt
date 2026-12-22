package org.everykurdishvoice.app

import android.app.Application
import android.content.Context

class EkvApplication : Application() {
    /** Manual DI: one container, built once. Small app, so no DI framework. */
    val container by lazy { AppContainer(this) }

    override fun attachBaseContext(base: Context) = super.attachBaseContext(Locales.wrap(base))

    override fun onCreate() {
        super.onCreate()
        Notifications.createChannels(this)
    }

    /** Real shortage only, not merely leaving the screen. The model loads again when the app is next opened, or at Speak. */
    @Suppress("DEPRECATION") // newer Android versions no longer send these, and close the app instead
    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        if (level == TRIM_MEMORY_RUNNING_CRITICAL || level >= TRIM_MEMORY_MODERATE) container.recognizer.trim()
    }
}

val Context.container: AppContainer get() = (applicationContext as EkvApplication).container
