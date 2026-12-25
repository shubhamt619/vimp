package io.github.shubhamt619.vimp

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SaveTest {
    private val items = List(3) { MediaItem("content://media/$it", MediaKind.VIDEO) }
    private val shown = mutableListOf<SaveStatus>()
    private val saved = ExportResult(ExportOutcome.SAVED, "content://gallery/new")

    private fun outcomes() = shown.last().results.map { it.outcome }

    @Test
    fun `one failure does not stop the rest`() = runBlocking {
        Batch(items).run(shown::add) { item, _ ->
            if (item == items[1]) ExportResult(ExportOutcome.UNSUPPORTED) else saved
        }
        assertEquals(
            listOf(ExportOutcome.SAVED, ExportOutcome.UNSUPPORTED, ExportOutcome.SAVED),
            outcomes(),
        )
        assertFalse(shown.last().running)
        assertTrue(shown.dropLast(1).all { it.running })
    }

    @Test
    fun `a full phone stops the rest`() = runBlocking {
        Batch(items).run(shown::add) { _, _ -> ExportResult(ExportOutcome.NO_SPACE) }
        assertEquals(listOf(ExportOutcome.NO_SPACE), outcomes())
    }

    @Test
    fun `cancel keeps what is finished`() = runBlocking {
        val second = CompletableDeferred<Unit>()
        val job = launch {
            Batch(items).run(shown::add) { item, onProgress ->
                if (item == items[1]) {
                    onProgress(40)
                    second.complete(Unit)
                    CompletableDeferred<Unit>().await()
                }
                saved
            }
        }
        second.await()
        assertEquals(40L, shown.last().percent)
        job.cancelAndJoin()
        assertEquals(listOf(ExportOutcome.SAVED, ExportOutcome.CANCELLED), outcomes())
        assertFalse(shown.last().running)
    }

    @Test
    fun `space is for every copy, and one more while it is being made`() {
        assertEquals(0L, SaveChecker.bytesNeeded(emptyList()))
        assertEquals(90L, SaveChecker.bytesNeeded(listOf(10, 30, 20)))
    }

    @Test
    fun `a video needs space for its saved size, not its original size`() {
        fun size(width: Int, height: Int, rate: Float?) =
            SaveChecker.videoBytes(VideoInfo(width, height, 52_000, true, rate)) / 1_000_000
        // One minute with the scenes, at about 9 megabits a second.
        assertEquals(66L, size(1920, 1080, 30f))
        assertEquals(66L, size(3840, 2160, null))
        assertEquals(size(1920, 1080, 60f), size(1920, 1080, 240f))
    }
}
