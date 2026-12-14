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
}

val Context.container: AppContainer get() = (applicationContext as EkvApplication).container
