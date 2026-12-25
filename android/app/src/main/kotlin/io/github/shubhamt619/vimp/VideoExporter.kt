package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.util.Log
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult as Media3Result
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import java.io.File
import java.io.IOException
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.math.min
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

/** Makes a copy of a video with the logo on it. Call it from the main thread. */
@androidx.annotation.OptIn(UnstableApi::class)
class VideoExporter(
    private val context: Context,
    private val logos: BrandLogos,
    private val gallery: Gallery,
) {
    private val folder = File(context.cacheDir, "export")

    suspend fun export(
        uri: Uri,
        placement: LogoPlacement,
        onProgress: (Int) -> Unit,
    ): ExportResult {
        val file = File(folder, "video.mp4")
        return try {
            val effects = withContext(Dispatchers.IO) {
                folder.deleteRecursively()
                folder.mkdirs()
                effectsFor(uri, placement)
            }
            transform(uri, effects, file, onProgress)
            ExportResult(ExportOutcome.SAVED, gallery.save(file).toString())
        } catch (error: UnsupportedVideo) {
            Log.w(TAG, "Video can't be read", error)
            ExportResult(ExportOutcome.UNSUPPORTED_VIDEO)
        } catch (error: ExportException) {
            Log.w(TAG, "Export failed: ${error.errorCodeName}", error)
            ExportResult(outcomeOf(error))
        } catch (error: IOException) {
            Log.w(TAG, "Video not saved", error)
            ExportResult(if (isFull()) ExportOutcome.NO_SPACE else ExportOutcome.FAILED)
        } finally {
            file.delete()
        }
    }

    private fun effectsFor(uri: Uri, placement: LogoPlacement): List<Effect> {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(context, uri)
            val width = retriever.number(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = retriever.number(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            val logo = logoFor(retriever, placement)
            return buildList {
                if (min(width, height) > SHORT_SIDE) add(Presentation.createForShortSide(SHORT_SIDE))
                add(OverlayEffect(listOf(LogoOverlay(logo, placement))))
            }
        } catch (error: RuntimeException) {
            // MediaMetadataRetriever reports damaged and unreadable files this way.
            throw UnsupportedVideo(error)
        } finally {
            retriever.release()
        }
    }

    /** Uses the logo for light videos only if there is one and the video is light behind it. */
    private fun logoFor(retriever: MediaMetadataRetriever, placement: LogoPlacement): Bitmap {
        val main = logos.bitmap(LogoSlot.MAIN) ?: throw IOException("No logo")
        val forLight = logos.bitmap(LogoSlot.LIGHT_VIDEOS) ?: return main
        val frame = retriever.getFrameAtTime(0) ?: return main
        val spot = LogoLayout.spot(frame.width, frame.height, main.width, main.height, placement)
        val behind = Bitmap.createBitmap(frame, spot.left, spot.top, spot.width, spot.height)
        val average = Bitmap.createScaledBitmap(behind.scaledTo(8, 8), 8, 8, true)
        val pixels = IntArray(64).also { average.getPixels(it, 0, 8, 0, 0, 8, 8) }
        return if (pixels.map(Color::luminance).average() > LIGHT) forLight else main
    }

    private suspend fun transform(
        uri: Uri,
        effects: List<Effect>,
        file: File,
        onProgress: (Int) -> Unit,
    ) = coroutineScope {
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setPortraitEncodingEnabled(true)
            .build()
        val item = EditedMediaItem.Builder(Media3Item.fromUri(uri))
            .setEffects(Effects(emptyList(), effects))
            .build()
        val composition = Composition.Builder(EditedMediaItemSequence.Builder(item).build())
            .setHdrMode(Composition.HDR_MODE_TONE_MAP_HDR_TO_SDR_USING_OPEN_GL)
            .build()

        val progress = launch {
            val holder = ProgressHolder()
            while (true) {
                if (transformer.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                    onProgress(holder.progress)
                }
                delay(200)
            }
        }
        try {
            suspendCancellableCoroutine { result ->
                transformer.addListener(object : Transformer.Listener {
                    override fun onCompleted(composition: Composition, done: Media3Result) {
                        result.resume(Unit)
                    }

                    override fun onError(
                        composition: Composition,
                        done: Media3Result,
                        error: ExportException,
                    ) {
                        result.resumeWithException(error)
                    }
                })
                result.invokeOnCancellation { transformer.cancel() }
                transformer.start(composition, file.path)
            }
        } finally {
            progress.cancel()
        }
    }

    private fun outcomeOf(error: ExportException): ExportOutcome = when {
        isFull() -> ExportOutcome.NO_SPACE
        error.errorCode in UNSUPPORTED -> ExportOutcome.UNSUPPORTED_VIDEO
        else -> ExportOutcome.FAILED
    }

    private fun isFull() = context.cacheDir.usableSpace < 50L * 1024 * 1024

    private fun MediaMetadataRetriever.number(key: Int): Int =
        extractMetadata(key)?.toIntOrNull()
            ?: throw UnsupportedVideo(IllegalArgumentException("No picture size"))

    private class UnsupportedVideo(cause: Exception) : Exception(cause)

    private companion object {
        const val TAG = "Vimp"
        const val SHORT_SIDE = 1080
        const val LIGHT = 0.4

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
