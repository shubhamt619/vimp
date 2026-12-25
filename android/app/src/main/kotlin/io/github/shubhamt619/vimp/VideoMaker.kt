package io.github.shubhamt619.vimp

import android.content.Context
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Composition
import androidx.media3.transformer.DefaultEncoderFactory
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.EditedMediaItemSequence
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult as Media3Result
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import androidx.media3.transformer.VideoEncoderSettings
import java.io.File
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine

/** Writes one MP4 from videos played one after another. Call it from the main thread. */
@androidx.annotation.OptIn(UnstableApi::class)
class VideoMaker(private val context: Context) {
    /**
     * With [hasSound], parts without sound are silent, so the sound stays in step. A [bitrate] is
     * only needed for more than the usual quality.
     */
    suspend fun make(
        parts: List<EditedMediaItem>,
        hasSound: Boolean,
        file: File,
        bitrate: Int? = null,
        onProgress: (Int) -> Unit = {},
    ) = coroutineScope {
        val settings = VideoEncoderSettings.Builder().apply { bitrate?.let(::setBitrate) }.build()
        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .setEncoderFactory(
                DefaultEncoderFactory.Builder(context)
                    .setRequestedVideoEncoderSettings(settings)
                    .build(),
            )
            .setPortraitEncodingEnabled(true)
            .build()
        val sequence = if (hasSound) {
            EditedMediaItemSequence.withAudioAndVideoFrom(parts)
        } else {
            EditedMediaItemSequence.withVideoFrom(parts)
        }
        val composition = Composition.Builder(sequence)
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
}
