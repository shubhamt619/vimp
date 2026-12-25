package io.github.shubhamt619.vimp

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.io.IOException
import java.io.OutputStream
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

/** Saves finished videos to an album called Vimp. */
class Gallery(private val context: Context) {
    /** Copies [video] to the gallery. If this fails or is cancelled, nothing is left behind. */
    suspend fun save(video: File): Uri = withContext(Dispatchers.IO) {
        val time = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMdd_HHmmss_SSS"))
        val name = "Vimp_$time.mp4"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveHidden(video, name)
        } else {
            saveInFolder(video, name)
        }
    }

    /** Android 10 and later hide the file from other apps until it is complete. */
    private suspend fun saveHidden(video: File, name: String): Uri {
        val resolver = context.contentResolver
        val details = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, MIME_TYPE)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$ALBUM")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, details)
            ?: throw IOException("The gallery gave no place to save to")
        var complete = false
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException("No output")
            output.use { copy(video, it) }
            val ready = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            complete = resolver.update(uri, ready, null, null) == 1
            if (!complete) throw IOException("The gallery did not accept the video")
            return uri
        } finally {
            if (!complete) resolver.delete(uri, null, null)
        }
    }

    @Suppress("DEPRECATION")
    private suspend fun saveInFolder(video: File, name: String): Uri {
        val movies = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES)
        val file = File(File(movies, ALBUM).apply { mkdirs() }, name)
        var complete = false
        try {
            file.outputStream().use { copy(video, it) }
            return addToGallery(file).also { complete = true }
        } finally {
            if (!complete) file.delete()
        }
    }

    private suspend fun addToGallery(file: File): Uri = suspendCancellableCoroutine { result ->
        MediaScannerConnection.scanFile(context, arrayOf(file.path), arrayOf(MIME_TYPE)) { _, uri ->
            if (uri != null) {
                result.resume(uri)
            } else {
                result.resumeWithException(IOException("The gallery did not accept the video"))
            }
        }
    }

    private suspend fun copy(from: File, to: OutputStream) {
        from.inputStream().use { input ->
            val buffer = ByteArray(1024 * 1024)
            while (true) {
                currentCoroutineContext().ensureActive()
                val count = input.read(buffer)
                if (count < 0) break
                to.write(buffer, 0, count)
            }
        }
    }

    private companion object {
        const val ALBUM = "Vimp"
        const val MIME_TYPE = "video/mp4"
    }
}
