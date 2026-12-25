package io.github.shubhamt619.vimp

import org.junit.Assert.assertEquals
import org.junit.Test

class MediaTest {
    private val types = mapOf(
        "content://media/1" to "video/mp4",
        "content://media/2" to "image/jpeg",
        "content://files/3" to "application/pdf",
        "file:///data/data/io.github.shubhamt619.vimp/secret.png" to "image/png",
    )

    @Test
    fun keepsVideosAndPhotosInTheOrderTheyWereShared() {
        val batch = MediaBatches.from(listOf("content://media/2", "content://media/1"), types::get)

        assertEquals(listOf(MediaKind.PHOTO, MediaKind.VIDEO), batch.items.map { it.kind })
        assertEquals(0, batch.skipped)
    }

    @Test
    fun countsFilesItCannotUse() {
        val batch = MediaBatches.from(types.keys.toList() + "content://gone/4", types::get)

        assertEquals(listOf("content://media/1", "content://media/2"), batch.items.map { it.uri })
        assertEquals(3, batch.skipped)
    }

    @Test
    fun usesAFileOnceWhenItIsSharedTwice() {
        val batch = MediaBatches.from(listOf("content://media/1", "content://media/1"), types::get)

        assertEquals(1, batch.items.size)
        assertEquals(0, batch.skipped)
    }

    @Test
    fun previewsAreReadAtASmallSizeButNeverTooSmall() {
        assertEquals(1, MediaPreviews.sampleSize(1000, 800, 1080))
        assertEquals(1, MediaPreviews.sampleSize(1920, 1080, 1080))
        assertEquals(4, MediaPreviews.sampleSize(3024, 4032, 1000))
        assertEquals(8, MediaPreviews.sampleSize(12000, 9000, 1080))
    }
}
