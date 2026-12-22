package org.everykurdishvoice.core.commands

/** Google's results page for [text]; null when there is nothing to search for. Its own page, so it needs no key or account. */
fun googleSearch(text: String): String? =
    text.trim().ifEmpty { null }?.let { "https://www.google.com/search?q=" + VoiceCommands.encoded(it) }
