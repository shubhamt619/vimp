package io.github.shubhamt619.vimp

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.util.Log
import java.io.FileNotFoundException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Keeps the app working on a save while it is closed or the phone is locked. */
class SaveService : Service() {
    private val scope = MainScope()
    private val notifications by lazy { SaveNotifications(this) }
    private var job: Job? = null

    override fun onBind(intent: Intent?) = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val request = Saves.request
        when {
            intent?.action == CANCEL -> {
                job?.cancel()
                if (job == null) stopSelf()
            }
            request != null -> {
                showInForeground()
                Saves.request = null
                job = scope.launch { save(request) }
            }
            job == null -> stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }

    /** Android 15 and later allow 6 hours of this a day. */
    override fun onTimeout(startId: Int, fgsType: Int) {
        job?.cancel()
    }

    private suspend fun save(request: Saves.Request) {
        val lock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "vimp:save")
        lock.acquire(LONGEST_MS)
        try {
            val logos = BrandLogos(applicationContext)
            val gallery = Gallery(applicationContext)
            val videos = VideoExporter(
                applicationContext,
                logos,
                BrandScenes(applicationContext),
                gallery,
            )
            val photos = PhotoExporter(applicationContext, logos, gallery)
            Batch(request.items).run(::show) { item, onProgress ->
                val uri = Uri.parse(item.uri)
                when {
                    !exists(uri) -> ExportResult(ExportOutcome.MISSING)
                    item.kind == MediaKind.VIDEO -> videos.export(uri, request.choices, onProgress)
                    else -> photos.export(uri, request.choices.placement)
                }
            }
        } finally {
            if (lock.isHeld) lock.release()
            stopForeground(STOP_FOREGROUND_REMOVE)
            finish()
            stopSelf()
        }
    }

    private fun show(status: SaveStatus) {
        if (Saves.status.value == status) return
        Saves.status.value = status
        if (status.running) notifications.showProgress(status)
    }

    private fun finish() {
        val status = Saves.status.value ?: return
        if (Saves.appVisible) return
        if (status.results.all { it.outcome == ExportOutcome.CANCELLED }) {
            // Stopped from the notification, so there is nothing to come back to.
            Saves.status.value = null
        } else {
            notifications.showResult(status)
        }
    }

    private suspend fun exists(uri: Uri): Boolean = withContext(Dispatchers.IO) {
        try {
            contentResolver.openAssetFileDescriptor(uri, "r")?.close()
            true
        } catch (error: FileNotFoundException) {
            Log.w(TAG, "File is gone", error)
            false
        } catch (error: SecurityException) {
            Log.w(TAG, "File is no longer shared", error)
            false
        }
    }

    private fun showInForeground() {
        val status = checkNotNull(Saves.status.value)
        val notification = notifications.progress(status)
        val id = SaveNotifications.PROGRESS
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM ->
                startForeground(id, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROCESSING)
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q ->
                startForeground(id, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            else -> startForeground(id, notification)
        }
    }

    companion object {
        private const val TAG = "Vimp"
        private const val CANCEL = "io.github.shubhamt619.vimp.CANCEL"
        private const val LONGEST_MS = 6L * 60 * 60 * 1000

        fun cancelIntent(context: Context): Intent =
            Intent(context, SaveService::class.java).setAction(CANCEL)
    }
}
