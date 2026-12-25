package io.github.shubhamt619.vimp

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity(), MediaHostApi {
    private val scope = MainScope()
    private val previewReaders = Dispatchers.IO.limitedParallelism(2)
    private var shareApi: ShareFlutterApi? = null
    private var initialShare: MediaBatch? = null
    private var pendingPick: CompletableDeferred<MediaBatch?>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Turning the phone or returning from the recent apps list must not repeat an old share.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) initialShare = readShare(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MediaHostApi.setUp(messenger, this)
        shareApi = ShareFlutterApi(messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MediaHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, null)
        shareApi = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val share = readShare(intent) ?: return
        val api = shareApi ?: return
        scope.launch {
            try {
                api.onShare(share)
            } catch (error: FlutterError) {
                Log.w(TAG, "Share not delivered", error)
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        pendingPick?.complete(null)
        super.onDestroy()
    }

    override fun takeInitialShare(): MediaBatch? = initialShare.also { initialShare = null }

    override suspend fun pickMedia(): MediaBatch? {
        pendingPick?.complete(null)
        val pick = CompletableDeferred<MediaBatch?>()
        pendingPick = pick
        @Suppress("DEPRECATION")
        startActivityForResult(pickerIntent(), PICK_REQUEST)
        return pick.await()
    }

    @Deprecated("FlutterActivity has no replacement for this yet.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val uris = if (resultCode == Activity.RESULT_OK) data?.pickedUris().orEmpty() else emptyList()
        pendingPick?.complete(if (uris.isEmpty()) null else batchOf(uris, null))
        pendingPick = null
    }

    override suspend fun loadPreview(uri: String, kind: MediaKind, maxSize: Long): ByteArray? =
        withContext(previewReaders) {
            try {
                MediaPreviews(applicationContext).load(Uri.parse(uri), kind, maxSize.toInt())
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                // The file may be damaged, deleted or no longer allowed. All mean "no preview".
                Log.w(TAG, "No preview", error)
                null
            }
        }

    private fun readShare(intent: Intent): MediaBatch? {
        val uris = when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(intent.streamExtra())
            Intent.ACTION_SEND_MULTIPLE -> intent.streamExtras()
            else -> return null
        }
        return batchOf(uris, intent.type)
    }

    private fun batchOf(uris: List<Uri>, fallbackType: String?): MediaBatch =
        MediaBatches.from(uris.map(Uri::toString)) { uri ->
            runCatching { contentResolver.getType(Uri.parse(uri)) }.getOrNull() ?: fallbackType
        }

    private fun pickerIntent(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES)
                .putExtra(MediaStore.EXTRA_PICK_IMAGES_MAX, MediaStore.getPickImagesMaxLimit())
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("*/*")
                .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("video/*", "image/*"))
                .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        }

    private fun Intent.pickedUris(): List<Uri> =
        clipData?.uris()?.takeIf { it.isNotEmpty() } ?: listOfNotNull(data)

    private fun ClipData.uris(): List<Uri> = (0 until itemCount).mapNotNull { getItemAt(it).uri }

    @Suppress("DEPRECATION")
    private fun Intent.streamExtra(): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }

    @Suppress("DEPRECATION")
    private fun Intent.streamExtras(): List<Uri> =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
        }.orEmpty().filterNotNull()

    private companion object {
        const val TAG = "Vimp"
        const val PICK_REQUEST = 1
    }
}
