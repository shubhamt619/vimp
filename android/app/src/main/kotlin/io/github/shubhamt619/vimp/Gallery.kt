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

/** Saves finished videos and photos to an album called Vimp. */
class Gallery(private val context: Context) {
    /** Leaves a little for the phone itself. */
    val freeBytes get() = context.cacheDir.usableSpace - 50L * 1024 * 1024
    val isFull get() = freeBytes < 0

    /** Copies [file] to the gallery. If this fails or is cancelled, nothing is left behind. */
    suspend fun save(file: File, kind: MediaKind): Uri = withContext(Dispatchers.IO) {
        val time = LocalDateTime.now().format(DateTimeFormatter.ofPattern("yyyyMMdd_HHmmss_SSS"))
        val album = when (kind) {
            MediaKind.VIDEO -> VIDEOS
            MediaKind.PHOTO -> PHOTOS
        }
        val name = "Vimp_$time.${album.extension}"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveHidden(file, name, album)
        } else {
            saveInFolder(file, name, album)
        }
    }

    /** Android 10 and later hide the file from other apps until it is complete. */
    private suspend fun saveHidden(from: File, name: String, album: Album): Uri {
        val resolver = context.contentResolver
        val details = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, album.type)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "${album.folder}/$NAME")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(album.collection, details)
            ?: throw IOException("The gallery gave no place to save to")
        var complete = false
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException("No output")
            output.use { copy(from, it) }
            val ready = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            complete = resolver.update(uri, ready, null, null) == 1
            if (!complete) throw IOException("The gallery did not accept the file")
            return uri
        } finally {
            if (!complete) resolver.delete(uri, null, null)
        }
    }

    @Suppress("DEPRECATION")
    private suspend fun saveInFolder(from: File, name: String, album: Album): Uri {
        val parent = Environment.getExternalStoragePublicDirectory(album.folder)
        val file = File(File(parent, NAME).apply { mkdirs() }, name)
        var complete = false
        try {
            file.outputStream().use { copy(from, it) }
            return addToGallery(file, album.type).also { complete = true }
        } finally {
            if (!complete) file.delete()
        }
    }

    private suspend fun addToGallery(file: File, type: String): Uri = suspendCancellableCoroutine { result ->
        MediaScannerConnection.scanFile(context, arrayOf(file.path), arrayOf(type)) { _, uri ->
            if (uri != null) {
                result.resume(uri)
            } else {
                result.resumeWithException(IOException("The gallery did not accept the file"))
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

    private class Album(
        val folder: String,
        val collection: Uri,
        val type: String,
        val extension: String,
    )

    private companion object {
        const val NAME = "Vimp"

        val VIDEOS = Album(
            folder = Environment.DIRECTORY_MOVIES,
            collection = MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
            type = "video/mp4",
            extension = "mp4",
        )
        val PHOTOS = Album(
            folder = Environment.DIRECTORY_PICTURES,
            collection = MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            type = "image/jpeg",
            extension = "jpg",
        )
    }
}
