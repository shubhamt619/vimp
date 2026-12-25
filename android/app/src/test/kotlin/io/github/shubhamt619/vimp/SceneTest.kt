package io.github.shubhamt619.vimp

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor.AudioFormat
import androidx.media3.common.audio.AudioProcessor.StreamMetadata
import androidx.media3.common.audio.GainProcessor
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SceneTest {
    private fun levels(slot: SceneSlot, vararg ms: Long) =
        ms.map { Fade(slot, sceneUs = 3_000_000).level(it * 1000) }

    @Test
    fun `an intro fades to black over its last half second`() {
        assertEquals(
            listOf(1f, 1f, 0.5f, 0f),
            levels(SceneSlot.INTRO, 0, 2500, 2750, 3000),
        )
    }

    @Test
    fun `an outro fades in over its first half second`() {
        assertEquals(
            listOf(0f, 0.5f, 1f, 1f),
            levels(SceneSlot.OUTRO, 0, 250, 500, 3000),
        )
    }

    @Test
    fun `times just outside a scene are never negative or too bright`() {
        assertEquals(listOf(1f, 0f), levels(SceneSlot.INTRO, -10, 3010))
        assertEquals(listOf(0f, 1f), levels(SceneSlot.OUTRO, -10, 3010))
    }

    /** Runs three seconds of steady sound through Media3, and returns its level at some times. */
    private fun soundLevels(slot: SceneSlot, vararg ms: Int): List<Int> {
        val rate = 44_100
        val processor = GainProcessor(SoundFade(Fade(slot, sceneUs = 3_000_000)))
        processor.configure(AudioFormat(rate, 1, C.ENCODING_PCM_16BIT))
        processor.flush(StreamMetadata.DEFAULT)
        val sound = ByteBuffer.allocateDirect(rate * 3 * 2).order(ByteOrder.nativeOrder())
        while (sound.hasRemaining()) sound.putShort(10_000)
        sound.flip()
        val out = mutableListOf<Short>()
        while (sound.hasRemaining()) {
            processor.queueInput(sound)
            val part = processor.output.order(ByteOrder.nativeOrder())
            while (part.hasRemaining()) out += part.short
        }
        assertEquals(rate * 3, out.size)
        // In hundreds, so tiny rounding differences don't matter.
        return ms.map { (out[(it.toLong() * rate / 1000).toInt()] + 50) / 100 }
    }

    @Test
    fun `sound fades with the picture`() {
        assertEquals(
            listOf(100, 100, 50, 0),
            soundLevels(SceneSlot.INTRO, 0, 2490, 2750, 2999),
        )
        assertEquals(
            listOf(0, 50, 100, 100),
            soundLevels(SceneSlot.OUTRO, 0, 250, 510, 2999),
        )
    }

    @Test
    fun `a scene is always 2 to 4 seconds and inside the video`() {
        assertEquals(1000L..4000L, BrandScenes.partOf(10_000, 1000, 3000))
        assertEquals(0L..2000L, BrandScenes.partOf(10_000, -5, 500))
        assertEquals(6000L..10_000L, BrandScenes.partOf(10_000, 9000, 60_000))
        assertEquals(0L..1970L, BrandScenes.partOf(1970, 0, 2000))
    }

    @Test
    fun `recognises MP4 and MOV files by their contents`() {
        fun start(name: String) = byteArrayOf(0, 0, 0, 24) + name.toByteArray()
        assertTrue(BrandScenes.isMp4(start("ftyp")))
        assertTrue(BrandScenes.isMp4(start("moov")))
        assertFalse(BrandScenes.isMp4(start("abcd")))
        assertFalse(BrandScenes.isMp4(ByteArray(8)))
        assertFalse(BrandScenes.isMp4(ByteArray(0)))
    }

    @Test
    fun `videos are saved at 1080p or less, with even sides`() {
        fun size(width: Int, height: Int) = VideoInfo(width, height, 1000, true).sizeWithin(1080)
        assertEquals(1920 to 1080, size(3840, 2160))
        assertEquals(1080 to 1920, size(2160, 3840))
        assertEquals(720 to 1280, size(720, 1280))
        assertEquals(480 to 854, size(479, 853))
    }
}
