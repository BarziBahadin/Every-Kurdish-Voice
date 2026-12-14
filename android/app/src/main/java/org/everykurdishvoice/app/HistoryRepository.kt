package org.everykurdishvoice.app

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.everykurdishvoice.core.history.HistoryAction
import org.everykurdishvoice.core.history.HistoryEntry
import org.everykurdishvoice.core.history.HistoryLog

/** [HistoryLog] as a flow for the screen. The file is in app storage and excluded from backup. */
class HistoryRepository(private val log: HistoryLog) {
    private val _entries = MutableStateFlow(log.entries)
    val entries: StateFlow<List<HistoryEntry>> = _entries

    fun record(text: String, action: HistoryAction) = update { log.record(text, action) }
    fun delete(id: String) = update { log.delete(id) }
    fun deleteAll() = update { log.deleteAll() }

    private fun update(change: () -> Unit) {
        change()
        _entries.value = log.entries
    }
}
