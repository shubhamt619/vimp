package io.github.shubhamt619.vimp

import android.content.Context
import android.net.Uri

/** Finds out before a save starts whether it will fit on the phone, and whether it will be long. */
class SaveChecker(private val context: Context, private val gallery: Gallery) {
    /** Slow, so call it away from the main thread. */
    fun check(items: List<MediaItem>): SaveCheck {
        val videos = items.filter { it.kind == MediaKind.VIDEO }.mapNotNull {
            try {
                readVideo(context, Uri.parse(it.uri), VideoInfo::of)
            } catch (_: UnreadableVideo) {
                // The save itself explains what is wrong with this one.
                null
            }
        }
        val photos = items.count { it.kind == MediaKind.PHOTO }
        val needed = bytesNeeded(videos.map(::videoBytes) + List(photos) { PHOTO_BYTES })
        return SaveCheck(
            problem = if (gallery.freeBytes < needed) ExportOutcome.NO_SPACE else null,
            longestMs = videos.maxOfOrNull { it.durationMs } ?: 0,
        )
    }

    companion object {
        private const val PHOTO_BYTES = 12_000_000L

        /** An intro and an outro of 4 seconds each. */
        private const val SCENES_MS = 8000

        /** Each file is finished in the app's own storage before it is copied to the gallery. */
        fun bytesNeeded(files: List<Long>) = files.sum() + (files.maxOrNull() ?: 0)

        /** About what Media3 aims for: 0.14 bits for each pixel of each picture, and the sound. */
        fun videoBytes(video: VideoInfo): Long {
            val (width, height) = video.sizeWithin(VideoExporter.SHORT_SIDE)
            val rate = (video.framesPerSecond ?: 30f).coerceAtMost(VideoExporter.MOST_FRAMES)
            val bitsPerSecond = width * height * rate * 0.14 + 200_000
            return (bitsPerSecond / 8 * (video.durationMs + SCENES_MS) / 1000).toLong()
        }
    }
}
