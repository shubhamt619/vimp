package io.github.shubhamt619.vimp

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Where the logo goes on a frame, in pixels from the top left. */
data class LogoSpot(val left: Int, val top: Int, val width: Int, val height: Int)

/** The size and position rules for the logo. They are described in the README. */
object LogoLayout {
    const val OPACITY = 0.85f
    private const val SIZE = 0.18f
    private const val MARGIN = 0.04f

    fun spot(
        frameWidth: Int,
        frameHeight: Int,
        logoWidth: Int,
        logoHeight: Int,
        placement: LogoPlacement,
    ): LogoSpot {
        val shortSide = min(frameWidth, frameHeight)
        val scale = shortSide * SIZE / max(logoWidth, logoHeight)
        val width = (logoWidth * scale).roundToInt().coerceAtLeast(1)
        val height = (logoHeight * scale).roundToInt().coerceAtLeast(1)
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
}
