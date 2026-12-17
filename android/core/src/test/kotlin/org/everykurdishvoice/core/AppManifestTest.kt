package org.everykurdishvoice.core

import org.everykurdishvoice.core.commands.VoiceCommands
import org.junit.jupiter.api.Test
import java.io.File
import kotlin.test.assertTrue

/** Checks the app's manifest from here, where plain JUnit already runs. The build checks the merged one for network permissions. */
class AppManifestTest {
    private val manifest = File("../app/src/main/AndroidManifest.xml").readText()

    /** Android hides apps that are not listed under <queries>, so "open WhatsApp" would fail without an error. */
    @Test
    fun `every app a command can open is listed`() {
        for (name in VoiceCommands.APPS.values.flatMap { it.third }) assertTrue("<package android:name=\"$name\" />" in manifest, name)
    }

    /** Owner, 2026-12-17: the person taps Send, never the app. */
    @Test
    fun `the app cannot send messages itself`() = assertTrue("SEND_SMS" !in manifest)
}
