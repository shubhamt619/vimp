package io.github.shubhamt619.vimp

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import java.io.File
import kotlinx.coroutines.flow.MutableStateFlow

/**
 * The save that is running, or the last one until the user has seen it. It belongs to the whole
 * app, so it carries on when the screen is closed. Use it from the main thread.
 */
object Saves {
    class Request(val items: List<MediaItem>, val choices: Choices)

    val status = MutableStateFlow<SaveStatus?>(null)

    /** Whether the user is looking at the app, so doesn't need a notification. */
    var appVisible = false

    /** Waiting for [SaveService] to start on it. */
    var request: Request? = null

    val running get() = request != null || status.value?.running == true

    fun start(context: Context, items: List<MediaItem>, choices: Choices) {
        if (running) return
        request = Request(items, choices)
        status.value = SaveStatus(items, emptyList(), 0, true)
        // Passing the files on lets the service read them after the screen is closed.
        val files = ClipData.newRawUri(null, Uri.parse(items.first().uri)).apply {
            items.drop(1).forEach { addItem(ClipData.Item(Uri.parse(it.uri))) }
        }
        val intent = Intent(context, SaveService::class.java)
        try {
            try {
                context.startForegroundService(
                    Intent(intent)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        .apply { clipData = files },
                )
            } catch (error: SecurityException) {
                // Some apps don't let their files be passed on. They work while the app is open.
                Log.w(TAG, "Files can't be passed on", error)
                context.startForegroundService(intent)
            }
        } catch (error: RuntimeException) {
            request = null
            status.value = null
            throw error
        }
    }

    fun cancel(context: Context) {
        if (running) context.startService(SaveService.cancelIntent(context))
    }

    /** Called when the user has seen the result. */
    fun clear() {
        if (!running) status.value = null
    }

    /** Files that were being written when the phone stopped the app. Slow. */
    fun removeLeftovers(context: Context) {
        if (!running) folder(context).deleteRecursively()
    }

    /** Where files are made before they go to the gallery. */
    fun folder(context: Context) = File(context.cacheDir, "export")

    private const val TAG = "Vimp"
}
