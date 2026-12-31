package io.github.shubhamt619.vimp

import android.graphics.Bitmap
import androidx.media3.common.OverlaySettings
import androidx.media3.common.util.Size
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.StaticOverlaySettings

/** Draws the logo on every frame. */
@UnstableApi
class LogoOverlay(
    private val logo: Bitmap,
    private val placement: LogoPlacement,
    private val size: LogoSize,
) : BitmapOverlay() {
    private lateinit var sized: Bitmap
    private lateinit var settings: OverlaySettings

    override fun configure(videoSize: Size) {
        super.configure(videoSize)
        val spot = LogoLayout.spot(
            videoSize.width,
            videoSize.height,
            logo.width,
            logo.height,
            placement,
            size,
        )
        sized = logo.scaledTo(spot.width, spot.height)
        // Media3 measures from the middle of the frame, from -1 to 1, with up as positive.
        val centreX = (spot.left + spot.width / 2f) / videoSize.width
        val centreY = (spot.top + spot.height / 2f) / videoSize.height
        settings = StaticOverlaySettings.Builder()
            .setAlphaScale(LogoLayout.OPACITY)
            .setBackgroundFrameAnchor(centreX * 2 - 1, 1 - centreY * 2)
            .build()
    }

    override fun getBitmap(presentationTimeUs: Long): Bitmap = sized

    override fun getOverlaySettings(presentationTimeUs: Long): OverlaySettings = settings
}
