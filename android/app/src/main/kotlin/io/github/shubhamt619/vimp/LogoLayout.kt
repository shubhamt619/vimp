package io.github.shubhamt619.vimp

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Where the logo goes on a frame, in pixels from the top left. */
data class LogoSpot(val left: Int, val top: Int, val width: Int, val height: Int)

/** The size and position rules for the logo. They are described in the README. */
object LogoLayout {
    const val OPACITY = 0.85f

    /** The usual size of the logo's longest side, as a share of the frame's shorter side. */
    private const val SIZE = 0.18f
    private const val MARGIN = 0.04f

    fun spot(
        frameWidth: Int,
        frameHeight: Int,
        logoWidth: Int,
        logoHeight: Int,
        placement: LogoPlacement,
        size: LogoSize = LogoSize.X1,
    ): LogoSpot {
        val shortSide = min(frameWidth, frameHeight)
        val (width, height) = sized(shortSide, logoWidth, logoHeight, size.times)
        val margin = (shortSide * MARGIN).roundToInt()
        val left = when (placement) {
            LogoPlacement.TOP_LEFT, LogoPlacement.BOTTOM_LEFT -> margin
            LogoPlacement.BOTTOM_CENTRE -> (frameWidth - width) / 2
            LogoPlacement.TOP_RIGHT, LogoPlacement.BOTTOM_RIGHT -> frameWidth - margin - width
        }
        val top = when (placement) {
            LogoPlacement.TOP_LEFT, LogoPlacement.TOP_RIGHT -> margin
            else -> frameHeight - margin - height
        }
        return LogoSpot(left, top, width, height)
    }

    /** The middle of an intro or outro. */
    fun middle(
        frameWidth: Int,
        frameHeight: Int,
        logoWidth: Int,
        logoHeight: Int,
        size: SceneLogoSize,
    ): LogoSpot {
        val shortSide = min(frameWidth, frameHeight)
        val (width, height) = sized(shortSide, logoWidth, logoHeight, size.times)
        return LogoSpot((frameWidth - width) / 2, (frameHeight - height) / 2, width, height)
    }

    private fun sized(shortSide: Int, width: Int, height: Int, times: Float): Pair<Int, Int> {
        val scale = shortSide * SIZE * times / max(width, height)
        return (width * scale).roundToInt().coerceAtLeast(1) to
            (height * scale).roundToInt().coerceAtLeast(1)
    }

    private val LogoSize.times
        get() = when (this) {
            LogoSize.X1 -> 1f
            LogoSize.X2 -> 2f
            LogoSize.X2HALF -> 2.5f
            LogoSize.X4 -> 4f
        }

    private val SceneLogoSize.times
        get() = when (this) {
            SceneLogoSize.X2 -> 2f
            SceneLogoSize.X3 -> 3f
            SceneLogoSize.X5 -> 5f
        }
}
