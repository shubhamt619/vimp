package io.github.shubhamt619.vimp

import android.graphics.Bitmap
import android.graphics.Color

/** The logo to draw on a picture, and where. */
class PlacedLogo(val slot: LogoSlot, val bitmap: Bitmap, val spot: LogoSpot)

/** The main logo and, if the user added one, the logo for light pictures. */
class LogoPair(val main: Bitmap, private val forLight: Bitmap?) {
    /** Uses the logo for light pictures only if [frame] is light behind it. */
    fun on(frame: Bitmap, placement: LogoPlacement, size: LogoSize): PlacedLogo {
        val spot = spotFor(main, frame, placement, size)
        if (forLight == null || !isLight(frame, spot)) return PlacedLogo(LogoSlot.MAIN, main, spot)
        return PlacedLogo(LogoSlot.LIGHT_VIDEOS, forLight, spotFor(forLight, frame, placement, size))
    }

    /** The logo that suits a plain background. */
    fun on(colour: Int): Bitmap = if (Color.luminance(colour) > LIGHT) forLight ?: main else main

    private fun spotFor(
        logo: Bitmap,
        frame: Bitmap,
        placement: LogoPlacement,
        size: LogoSize,
    ) = LogoLayout.spot(frame.width, frame.height, logo.width, logo.height, placement, size)

    private fun isLight(frame: Bitmap, spot: LogoSpot): Boolean {
        val behind = Bitmap.createBitmap(frame, spot.left, spot.top, spot.width, spot.height)
        val pixels = IntArray(64)
        behind.scaledTo(8, 8).getPixels(pixels, 0, 8, 0, 0, 8, 8)
        return pixels.map(Color::luminance).average() > LIGHT
    }

    private companion object {
        const val LIGHT = 0.4
    }
}
