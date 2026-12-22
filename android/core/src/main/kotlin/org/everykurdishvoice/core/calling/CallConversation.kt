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
    /** Whether a call can open now; if not, «unlock first» comes before the question, which stays open. */
    private val unlocked: () -> Boolean = { true },
    /** False without the phone permission: only the dial pad opens, and the person presses call. */
    private val callsDirectly: () -> Boolean = { true },
    /** The interface is Kurmanji (or Badini): then every call text is Kurmanji. */
    private val interfaceKurmanji: () -> Boolean = { false },
) {
    var pending: Person? = null; private set
    var choices: List<Person> = emptyList(); private set
    private var viaWhatsApp = false
    private var helpOffered = false
    /** A Help sentence was heard for the open Help question. Each recording reaches here once (one microphone user at a time). */
    private var helpHeard = false
    private var question = ""
    private var deadline = 0L

    /** Texts are Kurmanji for a Kurmanji sentence or interface. Not yet checked by a native speaker. */
    private var kurmanji = false
    private fun say(sorani: String, kurmanji: String) = if (this.kurmanji) kurmanji else sorani
    /** The yes and no buttons. */
    val yesNo get() = CallMatcher.yesNo(kurmanji)
    /** The buttons for [choices]: the name, and the number when two people have the same name. */
    val choiceTitles get() = choices.map { p -> if (choices.count { it.name == p.name } > 1) "${p.name} ${leftToRight(p.phone)}" else p.name }
    private val emergency get() = Person(say("١١٢", "112"), EMERGENCY_NUMBER)
    private val unlockFirst get() = say("سەرەتا مۆبایلەکە بکەرەوە. ", "Pêşî telefonê veke. ")
    /** Said when the phone app would not open the call, or there was no number. */
    val notMade get() = say(NOT_MADE, "Telefon nehat kirin.")
    /** Said when WhatsApp will not open: the user agreed to WhatsApp, not to a phone call. */
    val whatsAppFailed get() = say(WHATSAPP_FAILED, "WhatsApp venebû, telefon nehat kirin.")

    val waiting get() = pending != null || choices.isNotEmpty()
    val confirming get() = pending != null
    val askingHelp get() = helpOffered

    fun clear() {
        pending = null
        choices = emptyList()
        helpOffered = false
        helpHeard = false
    }

    /** Handles a call request or a reply to one. A reply after 60 s is a new request. */
    suspend fun receive(text: String): CallReply {
        // A reply that is not yes, no or a name drops the question; the sentence is then a new request.
        var dropped = ""
        if (interfaceKurmanji()) kurmanji = true else latin(text)?.let { kurmanji = it }
        if (waiting && clock() > deadline) {
            clear()
            dropped = notMade
        }
        if (CallMatcher.asksForHelp(text)) {
            // Help again while the Help question is open is a yes (owner, 2026-12-22).
            val person = pending
            val reply = if (helpOffered && helpHeard && person != null && CallMatcher.isClearHelp(text)) agree(person) else askForHelp()
            helpHeard = waiting
            return reply
        }
        if (helpOffered && CallMatcher.isOnly112(text)) return agree(emergency)
        val person = pending
        // «دڵم زۆر دێشێت» is no answer: ask again, never close the Help question on a cry.
        if (askingHelp && person != null && CallMatcher.isCry(text) && CallMatcher.answer(text, person) == null && !CallMatcher.isCall(text)) {
            return askForHelp().also { helpHeard = waiting }
        }
        if (person != null) {
            // "Call 0750…" or "call Ahmed" while asked about Mum is a new request, not a yes to Mum.
            val newRequest = CallMatcher.isCall(text) &&
                (CallMatcher.role(text) != null || CallMatcher.number(text) != null || CallMatcher.words(text).size > 3)
            when (if (newRequest) null else CallMatcher.answer(text, person)) {
                true -> return agree(person)
                false -> {
                    clear()
                    return CallReply(true, say("باشە، پەیوەندی ناکەم.", "Baş e, ez telefon nakim."))
                }
                null -> {
                    clear()
                    dropped = say("تێنەگەیشتم، پەیوەندی نەکرا.", "Min fêm nekir, telefon nehat kirin.")
                    if (text.isBlank()) return CallReply(true, dropped)
                }
            }
        } else if (choices.isNotEmpty()) {
            val picked = if (CallMatcher.answer(text) == false) emptyList() else CallMatcher.find(text, choices)
            clear()
            if (picked.size == 1) return ask(picked[0])
            dropped = notMade
            // Only a sentence that is neither a name nor yes/no is routed anew.
            val newRequest = picked.isEmpty() && CallMatcher.answer(text) == null && text.isNotBlank()
            if (!newRequest) return CallReply(true, dropped)
        }
        if (!CallMatcher.isCall(text)) return CallReply(false, dropped)
        viaWhatsApp = allowWhatsApp() && CallMatcher.isWhatsApp(text)
        if (CallMatcher.says112(text)) return ask(emergency)
        CallMatcher.number(text)?.let { return ask(Person(it, it)) }
        CallMatcher.role(text, book.gender)?.let { r -> book.roles[r]?.takeIf { it.isNotEmpty() }?.let { return offer(it) } }
        val people = contacts()
        // «هاوار» was taken for a name, but the phone knows no Hawar: then it is a cry for help.
        if (!waiting && CallMatcher.isHelp(text) && CallMatcher.find(text, people.orEmpty(), book).isEmpty()) return askForHelp()
        people ?: return CallReply(true, say("ڕێگە بدە بە بینینی ناوەکان لە ڕێکخستنەکان.", "Di Mîhengan de destûrê bide navan."))
        return offer(CallMatcher.find(text, people, book))
    }

    /** Drops a question nobody answered within 60 s, so the wake service stops hearing the room for it. */
    fun expireIfDue(): Boolean {
        if (!waiting || clock() <= deadline) return false
        clear()
        return true
    }

    /** A tap on a family photo: ask «بەڵێ» first, as for a spoken request. */
    fun confirm(person: Person): CallReply {
        clear()
        kurmanji = interfaceKurmanji()
        viaWhatsApp = false
        return ask(person)
    }

    /** A tap on one of the [choices]. Not [receive]: «هاوار» is also a name. */
    fun pick(person: Person): CallReply? {
        if (person !in choices) return null
        clear()
        return ask(person)
    }

    /** A call already confirmed with «بەڵێ» elsewhere («دووبارە پەیوەندی بکەرەوە»). On a locked phone it asks after unlocking. */
    fun confirmed(person: Person): CallReply {
        clear()
        viaWhatsApp = false
        return if (unlocked()) agree(person) else ask(person)
    }

    private fun offer(found: List<Person>): CallReply = when (found.size) {
        0 -> CallReply(true, say("ئەو کەسەم نەدۆزییەوە.", "Min ew kes nedît."))
        1 -> ask(found[0])
        else -> {
            choices = found.take(5)
            deadline = clock() + TIMEOUT
            CallReply(true, say("کامیان؟ ", "Kîjan? ") + choices.joinToString("، ") { it.name })
        }
    }

    /**
     * Saying «یارمەتی». One «بەڵێ» calls the emergency contact; «١١٢» calls 112.
     * With no emergency contact, «بەڵێ» calls 112.
     */
    fun askForHelp(): CallReply {
        clear()
        viaWhatsApp = false
        helpOffered = true
        return ask(book.emergency ?: emergency, if (book.emergency == null) "" else say(" یان بڵێ ١١٢.", " An bêje 112."))
    }

    /** The red Help button: a tap has no words, so the interface decides the language. */
    fun tappedHelp(): CallReply {
        kurmanji = interfaceKurmanji()
        return askForHelp()
    }

    private fun ask(person: Person, more: String = ""): CallReply {
        pending = person
        deadline = clock() + TIMEOUT
        question = say("پەیوەندی بە ${person.name} بکەم${if (viaWhatsApp) " لە واتساپ" else ""}؟", "Telefonî ${person.name} bikim${if (viaWhatsApp) " bi WhatsAppê" else ""}?") + more
        return CallReply(true, if (unlocked()) question else unlockFirst + question)
    }

    /** Yes to [person]. On a locked phone the question stays open, within its 60 s, so a yes after unlocking calls. */
    private fun agree(person: Person): CallReply {
        if (!unlocked()) {
            if (pending != person) { // «١١٢» instead of the emergency contact
                pending = person
                question = say("پەیوەندی بە ${person.name} بکەم؟", "Telefonî ${person.name} bikim?")
            }
            return CallReply(true, unlockFirst + question)
        }
        val dial = Dial(PhoneNumber.dialable(person.phone), viaWhatsApp)
        clear()
        if (dial.number.isEmpty()) return CallReply(true, notMade)
        val reply = if (dial.whatsApp || callsDirectly()) say("پەیوەندی دەکەم بە ${person.name}", "Ez telefonî ${person.name} dikim")
        else "ژمارەی ${person.name} ئامادەیە، دوگمەی پەیوەندی دابگرە." // Android only: no Kurmanji from iOS yet
        return CallReply(true, reply, dial)
    }

    companion object {
        private const val TIMEOUT = 60_000L

        /** Said when the phone app would not open the call, or there was no number. */
        const val NOT_MADE = "پەیوەندی نەکرا."

        /** Said when WhatsApp will not open: the user agreed to WhatsApp, not to a phone call. */
        const val WHATSAPP_FAILED = "واتساپ نەکرایەوە، پەیوەندی نەکرا."

        /** Latin letters mean Kurmanji; the first letter decides. null without letters («١١٢»). */
        private fun latin(text: String) = text.firstOrNull(Char::isLetter)?.let { it.code < 0x0250 }
    }
}
