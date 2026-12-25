package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.net.Uri
import android.util.Log
import java.io.File
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/** Makes a copy of a photo with the logo on it. The copy holds no location or camera details. */
class PhotoExporter(
    private val context: Context,
    private val logos: BrandLogos,
    private val gallery: Gallery,
) {
    suspend fun export(uri: Uri, placement: LogoPlacement): ExportResult =
        withContext(Dispatchers.IO) {
            val photo = try {
                open(uri)
            } catch (error: IOException) {
                Log.w(TAG, "Photo can't be read", error)
                return@withContext ExportResult(ExportOutcome.UNSUPPORTED)
            } catch (error: SecurityException) {
                Log.w(TAG, "Photo not allowed", error)
                return@withContext ExportResult(ExportOutcome.UNSUPPORTED)
            }
            ensureActive()
            val file = File(File(context.cacheDir, "export").apply { mkdirs() }, "photo.jpg")
            try {
                draw(photo, placement)
                file.outputStream().use {
                    if (!photo.compress(Bitmap.CompressFormat.JPEG, QUALITY, it)) {
                        throw IOException("Photo not written")
                    }
                }
                ExportResult(ExportOutcome.SAVED, gallery.save(file, MediaKind.PHOTO).toString())
            } catch (error: IOException) {
                Log.w(TAG, "Photo not saved", error)
                ExportResult(if (gallery.isFull) ExportOutcome.NO_SPACE else ExportOutcome.FAILED)
            } finally {
                photo.recycle()
                file.delete()
            }
        }

    private fun open(uri: Uri): Bitmap {
        val photos = Photos(context)
        return try {
            photos.open(uri) { width, height -> sampleSize(width, height, MOST_PIXELS) }
        } catch (error: OutOfMemoryError) {
            Log.w(TAG, "Photo too large for this phone, so it is made smaller", error)
            photos.open(uri) { width, height -> sampleSize(width, height, MOST_PIXELS / 4) }
        }
    }

    private fun draw(photo: Bitmap, placement: LogoPlacement) {
        val pair = logos.pair() ?: throw IOException("No logo")
        val logo = pair.on(photo, placement)
        val spot = logo.spot
        val paint = Paint(Paint.FILTER_BITMAP_FLAG).apply {
            alpha = (255 * LogoLayout.OPACITY).toInt()
        }
        val sized = logo.bitmap.scaledTo(spot.width, spot.height)
        Canvas(photo).drawBitmap(sized, spot.left.toFloat(), spot.top.toFloat(), paint)
    }

    companion object {
        private const val TAG = "Vimp"
        private const val QUALITY = 95

        /** An open photo takes 4 bytes for each pixel, so this one takes 128 MB. */
        private const val MOST_PIXELS = 32_000_000L

        /** The smallest power of two that brings the photo down to [most] pixels. */
        fun sampleSize(width: Int, height: Int, most: Long): Int {
            var size = 1
            while ((width / size).toLong() * (height / size) > most) size *= 2
            return size
        }
    }
}
