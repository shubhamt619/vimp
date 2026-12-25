package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.graphics.PorterDuff
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import java.io.IOException
import java.io.InputStream

/** Opens photos upright, in ordinary colours and ready to draw on. */
class Photos(private val context: Context) {
    /** [sampleSize] gets the full width and height. Returning 2 opens the photo at half size. */
    fun open(uri: Uri, sampleSize: (Int, Int) -> Int): Bitmap {
        val photo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = ImageDecoder.createSource(context.contentResolver, uri)
            ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.isMutableRequired = true
                decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
                decoder.setTargetSampleSize(sampleSize(info.size.width, info.size.height))
            }
        } else {
            openOnAndroid8(uri, sampleSize)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            // Extra brightness for HDR screens. It would shine through the logo.
            photo.gainmap = null
        }
        // Photos are saved as JPEG, which would turn see-through parts black.
        if (photo.hasAlpha()) Canvas(photo).drawColor(Color.WHITE, PorterDuff.Mode.DST_OVER)
        return photo
    }

    /** Android 8 has no ImageDecoder, so the photo has to be turned upright here. */
    private fun openOnAndroid8(uri: Uri, sampleSize: (Int, Int) -> Int): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        read(uri) { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0) throw IOException("Not a photo")
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSize(bounds.outWidth, bounds.outHeight)
            inMutable = true
            inPreferredColorSpace = ColorSpace.get(ColorSpace.Named.SRGB)
        }
        val photo = read(uri) { BitmapFactory.decodeStream(it, null, options) }
            ?: throw IOException("Photo can't be read")
        val orientation = read(uri) {
            ExifInterface(it).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        }
        val turn = uprightFrom(orientation)
        if (turn.isIdentity) return photo
        return Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, turn, true)
    }

    private fun <T> read(uri: Uri, use: (InputStream) -> T): T {
        val input = context.contentResolver.openInputStream(uri) ?: throw IOException("No file")
        return input.use(use)
    }

    private fun uprightFrom(orientation: Int) = Matrix().apply {
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> postScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> postRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> postScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                postRotate(90f)
                postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> postRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                postRotate(-90f)
                postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> postRotate(-90f)
        }
    }
}
