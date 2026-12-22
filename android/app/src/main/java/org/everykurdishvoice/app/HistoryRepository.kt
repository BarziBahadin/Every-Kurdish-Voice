package org.everykurdishvoice.app

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.history.HistoryEntry
import org.everykurdishvoice.core.history.HistoryLog

/** [HistoryLog] as a flow for the screen. The file is in app storage and excluded from backup. */
class HistoryRepository(val log: HistoryLog) {
    private val _entries = MutableStateFlow(log.entries)
    val entries: StateFlow<List<HistoryEntry>> = _entries
    /** The last change is not on the phone: it is full. */
    private val _saveFailed = MutableStateFlow(log.saveFailed)
    val saveFailed: StateFlow<Boolean> = _saveFailed

    /** [replacing]: the misheard entry this text corrects. Returns the new entry's id. */
    fun record(text: String, action: HistoryAction, replacing: String? = null) = update { log.record(text, action, replacing = replacing) }
    /** False, with the entry kept, when it can't be saved. */
    fun delete(id: String) = update { log.delete(id) }
    fun deleteAll() = update { log.deleteAll() }
    /** Reads the file again if it couldn't be read before, and shows a change made elsewhere. */
    fun refresh() = update { log.load() }
    fun takeFailure() = log.takeFailure()

    private fun <T> update(change: () -> T): T = change().also {
        _entries.value = log.entries
        _saveFailed.value = log.saveFailed
    }
}
