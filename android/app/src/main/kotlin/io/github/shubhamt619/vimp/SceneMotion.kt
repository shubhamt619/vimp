package io.github.shubhamt619.vimp

import android.graphics.Matrix
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.MatrixTransformation
import androidx.media3.effect.RgbMatrix
import kotlin.math.min
import kotlin.math.pow

/**
 * How an intro or outro moves. The colour and the logo move as one picture, in front of black.
 * The preview in lib/src/scene_motion.dart uses the same numbers.
 */
class SceneMotion(private val animation: SceneAnimation, private val lengthUs: Long) {
    /**
     * [right] and [down] are how far it is from its place, as a share of the frame. [light] goes
     * from 0, which is black, to 1.
     */
    data class Moment(
        val scale: Float = 1f,
        val right: Float = 0f,
        val down: Float = 0f,
        val light: Float = 1f,
    )

    fun at(timeUs: Long): Moment {
        val arrived = (timeUs / min(ARRIVE_US, lengthUs * 0.4f)).coerceIn(0f, 1f)
        val left = ((lengthUs - timeUs) / min(LEAVE_US, lengthUs * 0.2f)).coerceIn(0f, 1f)
        val slowing = 1 - (1 - arrived).pow(3)
        return when (animation) {
            SceneAnimation.FADE -> Moment(light = min(arrived, left))
            SceneAnimation.ZOOM -> Moment(
                scale = 1 + ZOOM * (timeUs.toFloat() / lengthUs).coerceIn(0f, 1f),
                light = min(arrived, left),
            )
            SceneAnimation.SLIDE_UP -> Moment(down = 1 - slowing, light = left)
            SceneAnimation.SLIDE_ACROSS -> Moment(right = 1 - slowing, light = left)
            SceneAnimation.POP -> Moment(scale = pop(arrived), light = left)
        }
    }

    /** Grows a little too large, then settles. It is never quite 0, which can't be drawn. */
    private fun pop(arrived: Float): Float {
        val to = arrived - 1
        return (1 + (BOUNCE + 1) * to.pow(3) + BOUNCE * to.pow(2)).coerceAtLeast(0.02f)
    }

    private companion object {
        const val ARRIVE_US = 600_000f
        const val LEAVE_US = 300_000f

        /** The largest logo fills 90% of the frame, so this and the bounce keep it inside. */
        const val ZOOM = 0.1f
        const val BOUNCE = 1.7f
    }
}

/** Times count from the start of the finished video, not from the start of the scene. */
private class SceneClock {
    private var startUs = C.TIME_UNSET

    fun sinceStart(timeUs: Long): Long {
        if (startUs == C.TIME_UNSET) startUs = timeUs
        return timeUs - startUs
    }
}

/** Moves the picture. Use a new one for each scene in each export. */
@UnstableApi
class SceneMove(private val motion: SceneMotion) : MatrixTransformation {
    private val clock = SceneClock()

    override fun getMatrix(presentationTimeUs: Long): Matrix {
        val now = motion.at(clock.sinceStart(presentationTimeUs))
        // Media3 measures the frame from -1 to 1, with up as positive.
        return Matrix().apply {
            setScale(now.scale, now.scale)
            postTranslate(now.right * 2, -now.down * 2)
        }
    }
}

/** Fades the picture to or from black. Use a new one for each scene in each export. */
@UnstableApi
class SceneLight(private val motion: SceneMotion) : RgbMatrix {
    private val clock = SceneClock()

    override fun getMatrix(presentationTimeUs: Long, useHdr: Boolean): FloatArray {
        val light = motion.at(clock.sinceStart(presentationTimeUs)).light
        return floatArrayOf(
            light, 0f, 0f, 0f,
            0f, light, 0f, 0f,
            0f, 0f, light, 0f,
            0f, 0f, 0f, 1f,
        )
    }
}
