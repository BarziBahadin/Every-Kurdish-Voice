package org.everykurdishvoice.core.calling

import org.everykurdishvoice.core.calling.CallMatcher.EMERGENCY_NUMBER

/** A number to hand to the phone app. [whatsApp] opens the WhatsApp chat instead. */
data class Dial(val number: String, val whatsApp: Boolean)

/** [handled] false with a [message]: a question was dropped; say [message] only if nothing else answers the sentence. */
data class CallReply(val handled: Boolean, val message: String = "", val dial: Dial? = null)

/**
 * "پەیوەندی بە دایکم بکە" → find Mum → ask "پەیوەندی بە دایکم بکەم؟" → dial only after «بەڵێ».
 * Port of iOS `Calling`. No Android here: contacts come from [contacts] (null = no permission),
 * and dialling is returned as [CallReply.dial] for the app to perform.
 * [allowWhatsApp] is a Settings switch, off by default: WhatsApp goes online, so the owner decides (2026-12-14).
 */
class CallConversation(
    var book: FamilyBook = FamilyBook(),
    private val contacts: suspend () -> List<Person>?,
    private val clock: () -> Long = System::currentTimeMillis,
    private val allowWhatsApp: () -> Boolean = { false },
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
        if (CallMatcher.isHelp(text) && CallMatcher.answer(text) != true && !namedTarget) return askForHelp()
        if (helpOffered && CallMatcher.answer(text) != false && CallMatcher.says112(text)) {
            clear()
            return CallReply(true, "پەیوەندی دەکەم بە ١١٢", dial(EMERGENCY))
        }
        // A reply that is not yes, no or a name drops the question; the sentence is then a new request.
        var dropped = ""
        val person = pending
        if (person != null) {
            clear()
            // "Call 0750…" or "call Ahmed" while asked about Mum is a new request, not a yes to Mum
            // («بکە» is a yes word). A yes is short: «بەڵێ»، «بەڵێ پەیوەندی بکە».
            val newRequest = namedTarget || (CallMatcher.isCall(text) && CallMatcher.words(text).size > 3)
            when (if (newRequest) null else CallMatcher.answer(text)) {
                true -> return CallReply(true, "پەیوەندی دەکەم بە ${person.name}", dial(person))
                false -> return CallReply(true, "باشە، پەیوەندی ناکەم.")
                null -> {
                    dropped = "تێنەگەیشتم، پەیوەندی نەکرا."
                    if (text.isBlank()) return CallReply(true, dropped)
                }
            }
        } else if (choices.isNotEmpty()) {
            val picked = if (CallMatcher.answer(text) == false) emptyList() else CallMatcher.find(text, choices)
            clear()
            if (picked.size == 1) return ask(picked[0])
            dropped = "پەیوەندی نەکرا."
            // Only a sentence that is neither a name nor yes/no is routed anew.
            val newRequest = picked.isEmpty() && CallMatcher.answer(text) == null && text.isNotBlank()
            if (!newRequest) return CallReply(true, dropped)
        }
        if (!CallMatcher.isCall(text)) return CallReply(false, dropped)
        viaWhatsApp = allowWhatsApp() && CallMatcher.isWhatsApp(text)
        if (CallMatcher.says112(text)) return ask(EMERGENCY)
        CallMatcher.number(text)?.let { return ask(Person(it, it)) }
        CallMatcher.role(text, book.gender)?.let { r -> book.roles[r]?.takeIf { it.isNotEmpty() }?.let { return offer(it) } }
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

    /**
     * Saying «یارمەتی» or tapping the red Help tile. One «بەڵێ» calls the emergency contact; «١١٢» calls 112.
     * With no emergency contact, «بەڵێ» calls 112.
     */
    fun askForHelp(): CallReply {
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
