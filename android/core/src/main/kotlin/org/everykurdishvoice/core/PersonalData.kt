package org.everykurdishvoice.core

import org.everykurdishvoice.core.calling.FamilyFile
import org.everykurdishvoice.core.history.HistoryLog

/**
 * «هەموو زانیارییەکانم بسڕەوە» in Settings: everything the app keeps about the person. Port of iOS `PersonalData`.
 * Speech models and settings such as the language stay. Android keeps no recordings: the microphone goes straight to the recogniser.
 */
object PersonalData {
    /** Does all of it, also when one part fails. False when something is still there. */
    fun deleteAll(history: HistoryLog, family: FamilyFile, router: Router): Boolean =
        listOf(history.deleteAll(), family.deleteAll(), router.deleteAll()).all { it }
}
