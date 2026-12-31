package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import java.io.ByteArrayOutputStream
import kotlin.math.max
import kotlin.math.roundToInt

/** Makes small, upright preview pictures. Slow, so call it away from the main thread. */
class MediaPreviews(private val context: Context) {
    fun load(uri: Uri, kind: MediaKind, maxSize: Int): ByteArray =
        jpeg(picture(uri, kind, maxSize, MediaMetadataRetriever::middleFrame))

    /** Also says where the logo would go, using the same rules as the finished file. */
    fun loadWithLogo(uri: Uri, kind: MediaKind, maxSize: Int, logos: LogoPair?): LogoPreview {
        val picture = picture(uri, kind, maxSize, MediaMetadataRetriever::firstFrame)
        val spots = if (logos == null) emptyList() else LogoSize.entries.flatMap { size ->
            LogoPlacement.entries.map { placement ->
                val logo = logos.on(picture, placement, size)
                PreviewSpot(
                    placement = placement,
                    size = size,
                    logo = logo.slot,
                    left = logo.spot.left.toLong(),
                    top = logo.spot.top.toLong(),
                    width = logo.spot.width.toLong(),
                    height = logo.spot.height.toLong(),
                )
            }
        }
        return LogoPreview(
            picture = jpeg(picture),
            width = picture.width.toLong(),
            height = picture.height.toLong(),
            spots = spots,
        )
    }

    private fun picture(
        uri: Uri,
        kind: MediaKind,
        maxSize: Int,
        frame: (MediaMetadataRetriever) -> Bitmap?,
    ): Bitmap {
        val picture = when (kind) {
            MediaKind.VIDEO -> videoFrame(uri, frame)
            MediaKind.PHOTO ->
                Photos(context).open(uri) { width, height -> sampleSize(width, height, maxSize) }
        }
        return shrink(picture, maxSize)
    }

    private fun jpeg(picture: Bitmap): ByteArray = ByteArrayOutputStream().use {
        picture.compress(Bitmap.CompressFormat.JPEG, 85, it)
        it.toByteArray()
    }

    private fun videoFrame(uri: Uri, frame: (MediaMetadataRetriever) -> Bitmap?): Bitmap =
        readVideo(context, uri) {
            frame(it) ?: throw UnreadableVideo("No picture in the video")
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
