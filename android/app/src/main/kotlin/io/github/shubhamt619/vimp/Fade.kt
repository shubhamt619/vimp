package io.github.shubhamt619.vimp

import androidx.media3.common.C
import androidx.media3.common.audio.GainProcessor
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.RgbMatrix

/** How bright and loud a scene is at each moment, from 0 to 1. */
class Fade(private val slot: SceneSlot, private val sceneUs: Long) {
    /** An intro fades out at its end. An outro fades in at its start. */
    fun level(timeUs: Long): Float {
        val fromBlackUs = when (slot) {
            SceneSlot.INTRO -> sceneUs - timeUs
            SceneSlot.OUTRO -> timeUs
        }
        return (fromBlackUs.toFloat() / LENGTH_US).coerceIn(0f, 1f)
    }

    /** When it starts to get darker, or null if it never does. */
    val fadeOutUs: Long? = if (slot == SceneSlot.INTRO) sceneUs - LENGTH_US else null

    companion object {
        const val LENGTH_US = 500_000L
    }
}

/** Fades the picture to or from black. Use a new one for each scene in each export. */
@UnstableApi
class PictureFade(private val fade: Fade) : RgbMatrix {
    private var startUs = C.TIME_UNSET

    override fun getMatrix(presentationTimeUs: Long, useHdr: Boolean): FloatArray {
        // Times count from the start of the finished video, not from the start of the scene.
        if (startUs == C.TIME_UNSET) startUs = presentationTimeUs
        val level = fade.level(presentationTimeUs - startUs)
        return floatArrayOf(
            level, 0f, 0f, 0f,
            0f, level, 0f, 0f,
            0f, 0f, level, 0f,
            0f, 0f, 0f, 1f,
        )
    }
}

/** Fades the sound in step with the picture. */
@UnstableApi
class SoundFade(private val fade: Fade) : GainProcessor.GainProvider {
    override fun getGainFactorAtSamplePosition(samplePosition: Long, sampleRate: Int): Float =
        fade.level(samplePosition * C.MICROS_PER_SECOND / sampleRate)

    /** Media3 copies the sound unchanged up to here, and insists on an answer at full volume. */
    override fun isUnityUntil(samplePosition: Long, sampleRate: Int): Long {
        if (getGainFactorAtSamplePosition(samplePosition, sampleRate) < 1f) return C.TIME_UNSET
        val fadeOutUs = fade.fadeOutUs ?: return C.TIME_END_OF_SOURCE
        return (fadeOutUs * sampleRate / C.MICROS_PER_SECOND).coerceAtLeast(samplePosition + 1)
    }
}
