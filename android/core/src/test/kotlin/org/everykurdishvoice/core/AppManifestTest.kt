package org.everykurdishvoice.core

import org.everykurdishvoice.core.commands.VoiceCommands
import org.junit.jupiter.api.Test
import java.io.File
import kotlin.test.assertTrue

/** Checks the app's manifest and sources from here, where plain JUnit already runs. The build checks the merged one for network permissions. */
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

    /** Android's regular expressions (ICU) refuse this flag: the app would crash, while every test here passes. */
    @Test
    fun `no pattern uses a flag Android does not know`() {
        for (file in listOf(File("src/main"), File("../app/src/main")).flatMap { it.walkTopDown().filter { f -> f.extension == "kt" } }) {
            assertTrue(file.readLines().none { "Regex(" in it && "(?U" in it }, file.name)
        }
    }
}
