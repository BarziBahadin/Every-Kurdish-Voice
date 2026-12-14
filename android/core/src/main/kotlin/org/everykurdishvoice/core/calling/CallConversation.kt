package org.everykurdishvoice.core.calling

import org.everykurdishvoice.core.calling.CallMatcher.EMERGENCY_NUMBER

/** A number to hand to the phone app. [whatsApp] opens the WhatsApp chat instead. */
data class Dial(val number: String, val whatsApp: Boolean)

data class CallReply(val handled: Boolean, val message: String = "", val dial: Dial? = null)

/**
 * "پەیوەندی بە دایکم بکە" → find Mum → ask "پەیوەندی بە دایکم بکەم؟" → dial only after «بەڵێ».
 * Port of iOS `Calling`. No Android here: contacts come from [contacts] (null = no permission),
 * and dialling is returned as [CallReply.dial] for the app to perform.
 */
class CallConversation(
    var book: FamilyBook = FamilyBook(),
    private val contacts: suspend () -> List<Person>?,
    private val clock: () -> Long = System::currentTimeMillis,
) {
    var pending: Person? = null; private set
    var choices: List<Person> = emptyList(); private set
    private var viaWhatsApp = false
    private var helpOffered = false
    private var deadline = 0L

    val waiting get() = pending != null || choices.isNotEmpty()
    val confirming get() = pending != null

    fun clear() {
        pending = null
        choices = emptyList()
        helpOffered = false
    }

    /** Handles a call request or a reply to one. A reply after 60 s is a new request. */
    suspend fun receive(text: String): CallReply {
        if (waiting && clock() > deadline) clear()
        // "Help me call my son" is a call, not an emergency.
        val namedTarget = CallMatcher.isCall(text) && (CallMatcher.role(text) != null || CallMatcher.number(text) != null)
        if (CallMatcher.isHelp(text) && CallMatcher.answer(text) != true && !namedTarget) return offerHelp()
        if (helpOffered && CallMatcher.answer(text) != false && CallMatcher.says112(text)) {
            clear()
            return CallReply(true, "پەیوەندی دەکەم بە ١١٢", dial(EMERGENCY))
        }
        pending?.let { person ->
            clear()
            return when (CallMatcher.answer(text)) {
                true -> CallReply(true, "پەیوەندی دەکەم بە ${person.name}", dial(person))
                false -> CallReply(true, "باشە، پەیوەندی ناکەم.")
                null -> CallReply(true, "تێنەگەیشتم، پەیوەندی نەکرا.")
            }
        }
        if (choices.isNotEmpty()) {
            val picked = if (CallMatcher.answer(text) == false) emptyList() else CallMatcher.find(text, choices)
            clear()
            return if (picked.size == 1) ask(picked[0]) else CallReply(true, "پەیوەندی نەکرا.")
        }
        if (!CallMatcher.isCall(text)) return CallReply(false)
        viaWhatsApp = CallMatcher.isWhatsApp(text)
        if (CallMatcher.says112(text)) return ask(EMERGENCY)
        CallMatcher.number(text)?.let { return ask(Person(it, it)) }
        CallMatcher.role(text)?.let { r -> book.roles[r]?.takeIf { it.isNotEmpty() }?.let { return offer(it) } }
        val people = contacts() ?: return CallReply(true, "ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان.")
        return offer(CallMatcher.find(text, people, book))
    }

    /** A tap on a family photo: ask «بەڵێ» first, as for a spoken request. */
    fun confirm(person: Person): CallReply {
        clear()
        viaWhatsApp = false
        return ask(person)
    }

    private fun offer(found: List<Person>): CallReply = when (found.size) {
        0 -> CallReply(true, "ئەو کەسەم نەدۆزییەوە.")
        1 -> ask(found[0])
        else -> {
            choices = found.take(5)
            deadline = clock() + TIMEOUT
            CallReply(true, "کامیان؟ " + choices.joinToString("، ") { it.name })
        }
    }

    /** One «بەڵێ» calls the emergency contact; «١١٢» calls 112. With no emergency contact, «بەڵێ» calls 112. */
    private fun offerHelp(): CallReply {
        clear()
        viaWhatsApp = false
        helpOffered = true
        val person = book.emergency ?: EMERGENCY
        pending = person
        deadline = clock() + TIMEOUT
        val message = if (book.emergency == null) "پەیوەندی بە ١١٢ بکەم؟" else "پەیوەندی بە ${person.name} بکەم؟ یان بڵێ ١١٢."
        return CallReply(true, message)
    }

    private fun ask(person: Person): CallReply {
        pending = person
        deadline = clock() + TIMEOUT
        return CallReply(true, "پەیوەندی بە ${person.name} بکەم${if (viaWhatsApp) " لە واتساپ" else ""}؟")
    }

    private fun dial(person: Person): Dial {
        val digits = person.phone.filter { it == '+' || it.isDigit() }.map { if (it == '+') '+' else '0' + it.digitToInt() }
        return Dial(digits.joinToString(""), viaWhatsApp)
    }

    companion object {
        private const val TIMEOUT = 60_000L

        /** Said when WhatsApp will not open: the user agreed to WhatsApp, not to a phone call. */
        const val WHATSAPP_FAILED = "واتساپ نەکرایەوە، پەیوەندی نەکرا."
        private val EMERGENCY = Person("١١٢", EMERGENCY_NUMBER)
    }
}
