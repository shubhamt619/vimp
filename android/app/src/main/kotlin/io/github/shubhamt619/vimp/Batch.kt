package io.github.shubhamt619.vimp

import kotlinx.coroutines.CancellationException

/** Saves a group of videos and photos, one after another. */
class Batch(private val items: List<MediaItem>) {
    /**
     * One item going wrong doesn't stop the rest, unless they would all fail the same way. If this
     * is cancelled, the items that are already saved stay in the last status.
     */
    suspend fun run(
        show: (SaveStatus) -> Unit,
        save: suspend (MediaItem, onProgress: (Int) -> Unit) -> ExportResult,
    ) {
        val results = mutableListOf<ExportResult>()
        fun status(running: Boolean, percent: Int = 0) =
            SaveStatus(items, results.toList(), percent.toLong(), running)
        try {
            for (item in items) {
                show(status(running = true))
                val result = save(item) { show(status(running = true, percent = it)) }
                results += result
                if (result.outcome == ExportOutcome.NO_SPACE) break
            }
        } catch (error: CancellationException) {
            results += ExportResult(ExportOutcome.CANCELLED)
            throw error
        } finally {
            show(status(running = false))
        }
    }
}
