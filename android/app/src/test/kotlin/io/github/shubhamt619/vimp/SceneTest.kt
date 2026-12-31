package io.github.shubhamt619.vimp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SceneTest {
    private fun at(animation: SceneAnimation, ms: Long, lengthMs: Long = 2000) =
        SceneMotion(animation, lengthMs * 1000).at(ms * 1000)

    /** test/scene_test.dart checks the same numbers for the preview. */
    @Test
    fun `scenes move by the same numbers as the preview`() {
        fun check(animation: SceneAnimation, ms: Long, vararg expected: Double) {
            val now = at(animation, ms)
            val found = listOf(now.scale, now.right, now.down, now.light)
            for ((want, got) in expected.zip(found)) assertEquals("$animation", want, got.toDouble(), 0.001)
        }
        check(SceneAnimation.FADE, 0, 1.0, 0.0, 0.0, 0.0)
        check(SceneAnimation.FADE, 300, 1.0, 0.0, 0.0, 0.5)
        check(SceneAnimation.FADE, 1850, 1.0, 0.0, 0.0, 0.5)
        check(SceneAnimation.ZOOM, 1000, 1.05, 0.0, 0.0, 1.0)
        check(SceneAnimation.SLIDE_UP, 300, 1.0, 0.0, 0.125, 1.0)
        check(SceneAnimation.SLIDE_ACROSS, 300, 1.0, 0.125, 0.0, 1.0)
        check(SceneAnimation.POP, 0, 0.02, 0.0, 0.0, 1.0)
        check(SceneAnimation.POP, 300, 1.088, 0.0, 0.0, 1.0)
    }

    @Test
    fun `every animation settles in view, then ends in black`() {
        for (animation in SceneAnimation.entries) {
            for (lengthMs in listOf(1000L, 2000L, 3000L)) {
                val settled = at(animation, lengthMs / 2, lengthMs)
                assertEquals(0f, settled.right, 0f)
                assertEquals(0f, settled.down, 0f)
                assertEquals(1f, settled.light, 0f)
                assertEquals(0f, at(animation, lengthMs, lengthMs).light, 0f)
            }
        }
    }

    @Test
    fun `the largest logo stays inside the picture`() {
        for (animation in listOf(SceneAnimation.ZOOM, SceneAnimation.POP)) {
            val largest = (0L..2000L step 10).maxOf { at(animation, it).scale }
            assertTrue("$animation", largest * 0.9f < 1f)
        }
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
