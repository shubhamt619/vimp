package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.util.Log
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.GainProcessor
import androidx.media3.common.util.UnstableApi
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
    private val scenes: BrandScenes,
    private val gallery: Gallery,
) {
    private val folder = File(context.cacheDir, "export")

    suspend fun export(uri: Uri, choices: Choices, onProgress: (Int) -> Unit): ExportResult {
        val file = File(folder, "video.mp4")
        return try {
            val plan = withContext(Dispatchers.IO) {
                folder.deleteRecursively()
                folder.mkdirs()
                planFor(uri, choices)
            }
            VideoMaker(context).make(plan.parts, plan.hasSound, file, onProgress = onProgress)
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

    private class Plan(val parts: List<EditedMediaItem>, val hasSound: Boolean)

    private fun planFor(uri: Uri, choices: Choices): Plan = readVideo(context, uri) { video ->
        val info = VideoInfo.of(video)
        // Every part has to be the same size. Scenes are cropped to fill it.
        val (width, height) = info.sizeWithin(SHORT_SIDE)
        val fill = Presentation.createForWidthAndHeight(
            width,
            height,
            Presentation.LAYOUT_SCALE_TO_FIT_WITH_CROP,
        )
        val intro = if (choices.intro) scenes.stored(SceneSlot.INTRO) else null
        val outro = if (choices.outro) scenes.stored(SceneSlot.OUTRO) else null
        val main = part(
            uri,
            pictures = buildList {
                add(fill)
                if (choices.logo) {
                    val logo = logoFor(video, choices.placement)
                    add(OverlayEffect(listOf(LogoOverlay(logo, choices.placement))))
                }
            },
        )
        Plan(
            parts = listOfNotNull(intro?.let { part(it, fill) }, main, outro?.let { part(it, fill) }),
            hasSound = info.hasSound || intro?.info?.hasSound == true || outro?.info?.hasSound == true,
        )
    }

    private fun part(scene: StoredScene, fill: Presentation): EditedMediaItem {
        val fade = Fade(scene.slot, scene.info.durationMs * 1000)
        return part(
            Uri.fromFile(scene.file),
            pictures = listOf(fill, PictureFade(fade)),
            sounds = listOf(GainProcessor(SoundFade(fade))),
        )
    }

    private fun part(
        uri: Uri,
        pictures: List<Effect>,
        sounds: List<AudioProcessor> = emptyList(),
    ): EditedMediaItem =
        EditedMediaItem.Builder(Media3Item.fromUri(uri)).setEffects(Effects(sounds, pictures)).build()

    private fun logoFor(video: MediaMetadataRetriever, placement: LogoPlacement): Bitmap {
        val pair = logos.pair() ?: throw IOException("No logo")
        val frame = video.firstFrame() ?: return pair.main
        return pair.on(frame, placement).bitmap
    }

    private fun outcomeOf(error: ExportException): ExportOutcome = when {
        gallery.isFull -> ExportOutcome.NO_SPACE
        error.errorCode in UNSUPPORTED -> ExportOutcome.UNSUPPORTED
        else -> ExportOutcome.FAILED
    }

    private companion object {
        const val TAG = "Vimp"
        const val SHORT_SIDE = 1080

        val UNSUPPORTED = setOf(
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
