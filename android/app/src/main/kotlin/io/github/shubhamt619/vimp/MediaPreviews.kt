package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.roundToInt

/** Makes small, upright preview pictures. Slow, so call it away from the main thread. */
class MediaPreviews(private val context: Context) {
    fun load(uri: Uri, kind: MediaKind, maxSize: Int): ByteArray? {
        val bitmap = when (kind) {
            MediaKind.VIDEO -> videoFrame(uri)
            MediaKind.PHOTO -> photo(uri, maxSize)
        } ?: return null
        return ByteArrayOutputStream().use {
            shrink(bitmap, maxSize).compress(Bitmap.CompressFormat.JPEG, 85, it)
            it.toByteArray()
        }
    }

    private fun videoFrame(uri: Uri): Bitmap? {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(context, uri)
            retriever.getFrameAtTime(0)
        } finally {
            retriever.release()
        }
    }

    private fun photo(uri: Uri, maxSize: Int): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val source = ImageDecoder.createSource(context.contentResolver, uri)
            return ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                decoder.setTargetSampleSize(sampleSize(info.size.width, info.size.height, maxSize))
            }
        }
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        open(uri) { BitmapFactory.decodeStream(it, null, bounds) }
        val options = BitmapFactory.Options().apply {
            inSampleSize = sampleSize(bounds.outWidth, bounds.outHeight, maxSize)
        }
        val bitmap = open(uri) { BitmapFactory.decodeStream(it, null, options) } ?: return null
        val degrees = open(uri) { ExifInterface(it).rotationDegrees() } ?: 0
        if (degrees == 0) return bitmap
        val turn = Matrix().apply { postRotate(degrees.toFloat()) }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, turn, true)
    }

    private fun <T> open(uri: Uri, read: (java.io.InputStream) -> T): T? =
        context.contentResolver.openInputStream(uri)?.use(read)

    private fun ExifInterface.rotationDegrees(): Int =
        when (getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            else -> 0
        }

    private fun shrink(bitmap: Bitmap, maxSize: Int): Bitmap {
        val scale = maxSize.toFloat() / max(bitmap.width, bitmap.height)
        if (scale >= 1) return bitmap
        val width = (bitmap.width * scale).roundToInt().coerceAtLeast(1)
        val height = (bitmap.height * scale).roundToInt().coerceAtLeast(1)
        return Bitmap.createScaledBitmap(bitmap, width, height, true)
    }

    companion object {
        /** The largest power of two that keeps the longest side at [maxSize] or more. */
        fun sampleSize(width: Int, height: Int, maxSize: Int): Int {
            var size = 1
            while (max(width, height) / (size * 2) >= maxSize) size *= 2
            return size
        }
    }
}
