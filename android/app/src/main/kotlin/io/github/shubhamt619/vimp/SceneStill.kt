package io.github.shubhamt619.vimp

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import java.io.File
import java.io.IOException

/** The picture an intro or outro is made from: a colour with the logo in the middle. */
class SceneStill(private val style: SceneStyle, private val logos: LogoPair) {
    /** Slow, so call it away from the main thread. */
    fun write(width: Int, height: Int, file: File) {
        val picture = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(picture)
        canvas.drawColor(style.colour.argb)
        val logo = logos.on(style.colour.argb)
        val spot = LogoLayout.middle(width, height, logo.width, logo.height, style.logoSize)
        canvas.drawBitmap(
            logo.scaledTo(spot.width, spot.height),
            spot.left.toFloat(),
            spot.top.toFloat(),
            Paint(Paint.FILTER_BITMAP_FLAG),
        )
        file.outputStream().use {
            if (!picture.compress(Bitmap.CompressFormat.PNG, 100, it)) {
                throw IOException("Scene not written")
            }
        }
    }
}

/** The same colours as in lib/src/scene_motion.dart. */
private val SceneColour.argb
    get() = when (this) {
        SceneColour.BLACK -> 0xFF000000
        SceneColour.WHITE -> 0xFFFFFFFF
        SceneColour.MAROON -> 0xFF4E0D1A
        SceneColour.GOLD -> 0xFFC9A24A
    }.toInt()
