package org.everykurdishvoice.core.commands

import kotlinx.serialization.Serializable
import org.everykurdishvoice.core.PrivateFile
import java.io.File

/** One note, dose or glass, or the birth year, to delete it on its own. [text] is as said; empty for a dose or a glass of water. */
data class HealthRecord(val kind: Kind, val text: String = "", val date: Long? = null, internal val note: CommandStore.Note? = null) {
    /** [roots]: how the words begin that mean it, with ڕ ۆ ێ written ر و ی. The first kind that fits wins. The names are in the saved file. */
    enum class Kind(val sorani: String, val kurmanji: String, internal val roots: List<String>) {
        PRESSURE("پەستانی خوێن", "tansiyon", listOf("پەستان", "زەخت", "فشار", "tansiyon")),
        SUGAR("شەکر", "şekir", listOf("شەکر", "şekir")),
        MEDICINE("تۆماری خواردنی دەرمان", "tomara derman", listOf("دەرمان", "حەب", "derman")),
        WATER("تۆماری ئاو خواردنەوە", "tomara avê", listOf("ئاو", "ئاڤ", "avê")),
        WEIGHT("کێش", "kêş", listOf("کیش", "وەزن", "kêş", "giran")),
        TEMPERATURE("پلەی گەرمی", "germahî", listOf("گەرم", "germ")),
        PAIN("ئازار", "êş", listOf("ئازار", "ئیش", "ژان", "êş")),
        SLEEP("خەو", "xew", listOf("خەو", "xew")),
        STEPS("هەنگاو", "gav", listOf("هەنگاو", "پینگاڤ", "gav")),
        PULSE("لێدانی دڵ", "lêdana dil", listOf("لیدان", "نەبز", "lêdan")),
        QUESTION("پرسیار بۆ دکتۆر", "pirs ji bo doktor", listOf("پرسیار", "پسیار", "pirs")),
        BLOOD("گرووپی خوێن", "koma xwînê", listOf("گروپ", "گرووپ", "koma", "grûp")),
        BIRTH_YEAR("ساڵی لەدایکبوون", "sala jidayikbûnê", listOf("لەدایک", "تەمەن", "jidayik", "temen")),
        BIRTHDAY("لەدایکبوون", "rojbûn", listOf("rojbûn", "ژدایک")),
        THING("لەبیرم بێت", "bîranîn", listOf("شت", "tişt")),
        DEBT("قەرز", "deyn", listOf("قەرز", "دەین", "deyn")),
        SPENDING("خەرجی", "xerc", listOf("خەرج", "مەسرەف", "xerc")),
        NUMBER("ژمارەی خۆت", "hejmara te", listOf("ژمار", "hejmar")),
        ADDRESS("ناونیشان", "navnîşan", listOf("ناونیشان", "ناڤونیشان", "navnîşan"));

        /** A new one replaces the old one. */
        internal val single get() = this == BLOOD || this == NUMBER || this == ADDRESS

        companion object {
            internal val health = listOf(PRESSURE, SUGAR, WEIGHT, TEMPERATURE, PAIN, SLEEP, STEPS, PULSE, QUESTION, BLOOD)
        }
    }
}

/**
 * What the person asked to keep, in one small JSON file on this phone: not backed up, never sent. Port of iOS `CommandStore`.
 * Times are epoch milliseconds. A field added later needs a default, or older files would count as damaged.
 */
class CommandStore(file: File) {
    @Serializable data class Note(val text: String, val date: Long)
    /** [title] is shown when it rings, also after the phone was restarted. */
    @Serializable data class Alarm(val id: String, val end: Long, val title: String)
    @Serializable data class Records(
        val notes: List<Note> = emptyList(), val list: List<String> = emptyList(),
        val pressure: List<Note> = emptyList(), val sugar: List<Note> = emptyList(),
        val water: List<Long> = emptyList(), val medicine: List<Long> = emptyList(),
        val birthYear: Long? = null, val dinarsPer100Dollars: Long? = null, val home: Home? = null,
        val dinarsPer100Euros: Long? = null,
        /** Where the car was parked. */
        val car: Home? = null,
        /** Everything else that is written down. */
        private val logs: Map<HealthRecord.Kind, List<Note>> = emptyMap(),
    ) {
        fun log(kind: HealthRecord.Kind): List<Note> = when (kind) {
            HealthRecord.Kind.PRESSURE -> pressure
            HealthRecord.Kind.SUGAR -> sugar
            else -> logs[kind].orEmpty()
        }
        fun with(kind: HealthRecord.Kind, notes: List<Note>): Records = when (kind) { // these two had a place of their own first
            HealthRecord.Kind.PRESSURE -> copy(pressure = notes)
            HealthRecord.Kind.SUGAR -> copy(sugar = notes)
            else -> copy(logs = logs + (kind to notes))
        }
        fun keep(kind: HealthRecord.Kind, note: Note) = with(kind, if (kind.single) listOf(note) else log(kind) + note)
    }
    @Serializable data class Home(val latitude: Double, val longitude: Double)
    /** Apart from [Records], so "undo" never loses track of an alarm that will still ring. */
    @Serializable data class Timers(val timer: Alarm? = null, val wake: Alarm? = null, val stopwatch: Long? = null)
    @Serializable private data class Saved(val records: Records = Records(), val timers: Timers = Timers())

    sealed interface Change {
        data class Edit(val before: Records) : Change
        data object Timer : Change
        data object Wake : Change
    }

    private val file = PrivateFile(file)
    private var saved: Saved? = null
    /** The last change the person made, for "undo". Anything that changes something later replaces or forgets it. */
    var last: Change? = null; private set
    val records get() = saved?.records ?: Records()
    val timers get() = saved?.timers ?: Timers()

    /** False when there is a file that can't be read now: then nothing may overwrite it. */
    fun load(): Boolean {
        if (saved != null) return true
        saved = when (val content = file.read(Saved.serializer())) {
            is PrivateFile.Content.Value -> content.value
            PrivateFile.Content.None -> Saved()
            PrivateFile.Content.NotYet -> return false
        }
        return true
    }

    fun change(edit: (Records) -> Records): Boolean {
        val before = saved ?: return false
        if (!write(before.copy(records = edit(before.records)))) return false
        last = Change.Edit(before.records)
        return true
    }

    fun changeTimers(change: Change? = null, edit: (Timers) -> Timers): Boolean {
        val before = saved ?: return false
        if (!write(before.copy(timers = edit(before.timers)))) return false
        last = change
        return true
    }

    fun forgetChange() { last = null }

    /** Takes back the last change to the records; timers are stopped by [VoiceCommands], which can silence them. */
    fun undo(): Boolean {
        val change = last as? Change.Edit ?: return false
        if (!write((saved ?: return false).copy(records = change.before))) return false
        last = null
        return true
    }

    private fun write(next: Saved): Boolean = file.write(Saved.serializer(), next).also { if (it) saved = next }

    /** Damaged copies too. False when a file is still there. */
    fun deleteAll(): Boolean {
        saved = null
        last = null
        return file.delete()
    }
}
