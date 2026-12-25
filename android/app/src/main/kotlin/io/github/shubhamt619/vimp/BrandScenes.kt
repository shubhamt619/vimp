package io.github.shubhamt619.vimp

import android.content.Context
import android.net.Uri
import android.util.Log
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import java.io.File
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

class StoredScene(val slot: SceneSlot, val file: File, val info: VideoInfo)

/** The user's intro and outro, cut to length and kept in the app's private storage. */
@androidx.annotation.OptIn(UnstableApi::class)
class BrandScenes(private val context: Context) {
    private val folder = File(context.filesDir, "brand")
    private val saving = Mutex()

    /** Slow, like everything here that reads a video, so call it away from the main thread. */
    fun scene(slot: SceneSlot): Scene? {
        val scene = stored(slot) ?: return null
        return Scene(
            picture = MediaPreviews(context).load(Uri.fromFile(scene.file), MediaKind.VIDEO, 480),
            durationMs = scene.info.durationMs,
        )
    }

    /** Returns null if there is no scene, or if it can't be read. */
    fun stored(slot: SceneSlot): StoredScene? {
        val file = file(slot).takeIf(File::exists) ?: return null
        return try {
            StoredScene(slot, file, readVideo(context, Uri.fromFile(file), VideoInfo::of))
        } catch (error: UnreadableVideo) {
            Log.w(TAG, "Stored scene can't be read", error)
            null
        }
    }

    fun remove(slot: SceneSlot) {
        file(slot).delete()
    }

    /** Says whether a video can be used for a scene. */
    fun check(uri: Uri): ScenePick {
        val info = try {
            if (!isMp4(start(uri))) return ScenePick(problem = SceneProblem.NOT_MP4)
            readVideo(context, uri, VideoInfo::of)
        } catch (error: Exception) {
            // The file may be damaged, deleted or no longer allowed.
            Log.w(TAG, "Scene can't be read", error)
            return ScenePick(problem = SceneProblem.UNREADABLE)
        }
        val problem = when {
            info.shortSide < SMALLEST -> SceneProblem.TOO_SMALL
            info.durationMs < SHORTEST_MS - SLACK_MS -> SceneProblem.TOO_SHORT
            else -> null
        }
        if (problem != null) return ScenePick(problem = problem)
        return ScenePick(
            SceneSource(
                uri = uri.toString(),
                durationMs = info.durationMs,
                width = info.width.toLong(),
                height = info.height.toLong(),
            ),
        )
    }

    /**
     * Cuts out part of a video and stores it, so the original is not needed again. It writes a new
     * file first, so a failure can't damage the scene already there. Call it from the main thread.
     */
    suspend fun save(slot: SceneSlot, uri: Uri, startMs: Long, lengthMs: Long) {
        val info = withContext(Dispatchers.IO) {
            folder.mkdirs()
            readVideo(context, uri, VideoInfo::of)
        }
        val part = partOf(info.durationMs, startMs, lengthMs)
        val clip = Media3Item.ClippingConfiguration.Builder()
            .setStartPositionMs(part.first)
            .setEndPositionMs(part.last)
            .build()
        val (width, height) = info.sizeWithin(SHORT_SIDE)
        val size = Presentation.createForWidthAndHeight(
            width,
            height,
            Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP,
        )
        val item = EditedMediaItem.Builder(
            Media3Item.Builder().setUri(uri).setClippingConfiguration(clip).build(),
        ).setEffects(Effects(emptyList(), listOf(size))).build()
        val new = File(folder, "new.mp4")
        // One at a time, because the user can leave and choose another scene while this runs.
        saving.withLock {
            try {
                VideoMaker(context).make({ listOf(item) }, info.hasSound, new, BITRATE)
                withContext(Dispatchers.IO) {
                    if (!new.renameTo(file(slot))) throw IOException("Scene not stored")
                }
            } finally {
                new.delete()
            }
        }
    }

    private fun start(uri: Uri): ByteArray {
        val input = context.contentResolver.openInputStream(uri) ?: throw IOException("No file")
        val bytes = ByteArray(8)
        input.use {
            var at = 0
            while (at < bytes.size) {
                val count = it.read(bytes, at, bytes.size - at)
                if (count < 0) break
                at += count
            }
        }
        return bytes
    }

    private fun file(slot: SceneSlot) = File(
        folder,
        when (slot) {
            SceneSlot.INTRO -> "intro.mp4"
            SceneSlot.OUTRO -> "outro.mp4"
        },
    )

    companion object {
        private const val TAG = "Vimp"
        private const val SMALLEST = 720
        private const val SHORT_SIDE = 1080
        private const val SHORTEST_MS = 2000L
        private const val LONGEST_MS = 4000L

        /** A video that says it lasts 2 seconds is often a few milliseconds shorter. */
        private const val SLACK_MS = 50L

        /** Scenes are encoded again in every export, so the stored copy is better than usual. */
        private const val BITRATE = 16_000_000

        private val MP4_STARTS = setOf("ftyp", "moov", "mdat", "wide", "free", "skip")

        /** MP4 and MOV files name their first section after a 4 byte length. */
        fun isMp4(start: ByteArray) =
            start.size >= 8 && String(start, 4, 4, Charsets.ISO_8859_1) in MP4_STARTS

        /** The start and end of a scene, never shorter or longer than allowed. */
        fun partOf(durationMs: Long, startMs: Long, lengthMs: Long): LongRange {
            val length = lengthMs.coerceIn(SHORTEST_MS, LONGEST_MS).coerceAtMost(durationMs)
            val start = startMs.coerceIn(0, durationMs - length)
            return start..start + length
        }
    }
}
