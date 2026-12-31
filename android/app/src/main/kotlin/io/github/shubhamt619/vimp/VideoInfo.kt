package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import kotlin.math.min
import kotlin.math.roundToInt

/** A video's shape the way it is watched, so a turned video has its sides swapped. */
data class VideoInfo(
    val width: Int,
    val height: Int,
    val durationMs: Long,
    val hasSound: Boolean,
    /** Null if Android doesn't say. */
    val framesPerSecond: Float? = null,
) {
    val shortSide get() = min(width, height)

    /** The size to save at: at most [most] on the short side, and even, as encoders need. */
    fun sizeWithin(most: Int): Pair<Int, Int> {
        val scale = min(1f, most.toFloat() / shortSide)
        return even(width * scale) to even(height * scale)
    }

    private fun even(size: Float) = (size / 2).roundToInt() * 2

    companion object {
        fun of(retriever: MediaMetadataRetriever): VideoInfo {
            val width = retriever.number(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = retriever.number(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            val turn = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
            val sideways = turn == "90" || turn == "270"
            val durationMs = retriever.number(MediaMetadataRetriever.METADATA_KEY_DURATION).toLong()
            return VideoInfo(
                width = if (sideways) height else width,
                height = if (sideways) width else height,
                durationMs = durationMs,
                hasSound = retriever
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) == "yes",
                framesPerSecond = frames(retriever)?.let { it * 1000f / durationMs.coerceAtLeast(1) },
            )
        }

        private fun frames(retriever: MediaMetadataRetriever): Int? {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return null
            val key = MediaMetadataRetriever.METADATA_KEY_VIDEO_FRAME_COUNT
            return retriever.extractMetadata(key)?.toIntOrNull()
        }

        private fun MediaMetadataRetriever.number(key: Int): Int =
            extractMetadata(key)?.toIntOrNull() ?: throw UnreadableVideo("No video details")
    }
}

class UnreadableVideo(message: String, cause: Exception? = null) : Exception(message, cause)

/** Opens a video to read its details and pictures. Slow, so call it away from the main thread. */
fun <T> readVideo(context: Context, uri: Uri, read: (MediaMetadataRetriever) -> T): T {
    val retriever = MediaMetadataRetriever()
    try {
        retriever.setDataSource(context, uri)
        return read(retriever)
    } catch (error: RuntimeException) {
        // MediaMetadataRetriever reports damaged and unreadable files this way.
        throw UnreadableVideo("Video can't be read", error)
    } finally {
        retriever.release()
    }
}

fun MediaMetadataRetriever.firstFrame(): Bitmap? = getFrameAtTime(0)

/** Shows the video itself, because an intro and outro are equally long and may be black. */
fun MediaMetadataRetriever.middleFrame(): Bitmap? =
    getFrameAtTime(VideoInfo.of(this).durationMs * 500, MediaMetadataRetriever.OPTION_CLOSEST)
        ?: firstFrame()
