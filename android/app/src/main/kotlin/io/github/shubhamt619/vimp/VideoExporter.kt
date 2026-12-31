package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.util.Log
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.FrameDropEffect
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import java.io.File
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Makes a copy of a video with the logo, intro and outro. Call it from the main thread. */
@androidx.annotation.OptIn(UnstableApi::class)
class VideoExporter(
    private val context: Context,
    private val logos: BrandLogos,
    private val gallery: Gallery,
) {
    private val folder = Saves.folder(context)

    suspend fun export(uri: Uri, choices: Choices, onProgress: (Int) -> Unit): ExportResult {
        val file = File(folder, "video.mp4")
        return try {
            make(uri, choices, file, onProgress)
            ExportResult(ExportOutcome.SAVED, gallery.save(file, MediaKind.VIDEO).toString())
        } catch (error: UnreadableVideo) {
            Log.w(TAG, "Video can't be read", error)
            ExportResult(ExportOutcome.UNSUPPORTED)
        } catch (error: ExportException) {
            Log.w(TAG, "Export failed: ${error.errorCodeName}", error)
            ExportResult(outcomeOf(error))
        } catch (error: IOException) {
            Log.w(TAG, "Video not saved", error)
            ExportResult(if (gallery.isFull) ExportOutcome.NO_SPACE else ExportOutcome.FAILED)
        } finally {
            file.delete()
        }
    }

    /** Some phones refuse large videos, or fail part way, so this tries again with a smaller one. */
    private suspend fun make(uri: Uri, choices: Choices, file: File, onProgress: (Int) -> Unit) {
        for (size in SIZES) {
            val plan = withContext(Dispatchers.IO) {
                folder.deleteRecursively()
                folder.mkdirs()
                planFor(uri, choices, size)
            }
            try {
                VideoMaker(context).make(plan.parts, plan.hasSound, file, onProgress = onProgress)
                return
            } catch (error: ExportException) {
                if (error.errorCode !in ENCODER || size == SIZES.last()) throw error
                Log.w(TAG, "The phone can't make this at $size", error)
            }
        }
    }

    /** [parts] makes new ones each time, because the scenes remember when they started. */
    private class Plan(val hasSound: Boolean, val parts: () -> List<EditedMediaItem>)

    private fun planFor(uri: Uri, choices: Choices, shortSide: Int): Plan = readVideo(context, uri) { video ->
        val info = VideoInfo.of(video)
        // Every part has to be the same size.
        val (width, height) = info.sizeWithin(shortSide)
        val fill = Presentation.createForWidthAndHeight(
            width,
            height,
            Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP,
        )
        val style = choices.scene?.takeIf { choices.intro || choices.outro }
        val picture = File(folder, "scene.png")
        if (style != null) SceneStill(style, logos()).write(width, height, picture)
        val logo = if (choices.logo) logoFor(video, choices) else null
        fun pictures() = buildList<Effect> {
            // Slow motion has up to 240 pictures a second. More than 60 only makes it slow to save.
            if ((info.framesPerSecond ?: 0f) > MOST_FRAMES + 2) {
                add(FrameDropEffect.createDefaultFrameDropEffect(MOST_FRAMES))
            }
            add(fill)
            if (logo != null) {
                add(OverlayEffect(listOf(LogoOverlay(logo, choices.placement, choices.size))))
            }
        }
        Plan(info.hasSound) {
            listOfNotNull(
                style?.takeIf { choices.intro }?.let { scene(it, picture) },
                EditedMediaItem.Builder(Media3Item.fromUri(uri))
                    .setEffects(Effects(emptyList(), pictures()))
                    .build(),
                style?.takeIf { choices.outro }?.let { scene(it, picture) },
            )
        }
    }

    /** Turns one still picture into a moving clip. */
    private fun scene(style: SceneStyle, picture: File): EditedMediaItem {
        val lengthMs = style.seconds * 1000
        val motion = SceneMotion(style.animation, lengthMs * 1000)
        val item = Media3Item.Builder()
            .setUri(Uri.fromFile(picture))
            .setMimeType(MimeTypes.IMAGE_PNG)
            .setImageDurationMs(lengthMs)
            .build()
        return EditedMediaItem.Builder(item)
            .setFrameRate(SCENE_FRAMES)
            .setEffects(Effects(emptyList(), listOf(SceneMove(motion), SceneLight(motion))))
            .build()
    }

    private fun logos(): LogoPair = logos.pair() ?: throw IOException("No logo")

    private fun logoFor(video: MediaMetadataRetriever, choices: Choices): Bitmap {
        val pair = logos()
        val frame = video.firstFrame() ?: return pair.main
        return pair.on(frame, choices.placement, choices.size).bitmap
    }

    private fun outcomeOf(error: ExportException): ExportOutcome = when {
        gallery.isFull -> ExportOutcome.NO_SPACE
        error.errorCode in UNSUPPORTED -> ExportOutcome.UNSUPPORTED
        else -> ExportOutcome.FAILED
    }

    companion object {
        const val SHORT_SIDE = 1080
        const val MOST_FRAMES = 60f
        private const val SCENE_FRAMES = 30

        private const val TAG = "Vimp"
        private val SIZES = listOf(SHORT_SIDE, 720, 480)

        private val ENCODER = setOf(
            ExportException.ERROR_CODE_ENCODER_INIT_FAILED,
            ExportException.ERROR_CODE_ENCODING_FAILED,
            ExportException.ERROR_CODE_ENCODING_FORMAT_UNSUPPORTED,
        )

        private val UNSUPPORTED = setOf(
            ExportException.ERROR_CODE_IO_UNSPECIFIED,
            ExportException.ERROR_CODE_IO_FILE_NOT_FOUND,
            ExportException.ERROR_CODE_IO_NO_PERMISSION,
            ExportException.ERROR_CODE_DECODER_INIT_FAILED,
            ExportException.ERROR_CODE_DECODING_FAILED,
            ExportException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED,
            // Media3 gives up when a damaged video stops producing pictures.
            ExportException.ERROR_CODE_MUXING_TIMEOUT,
        )
    }
}
