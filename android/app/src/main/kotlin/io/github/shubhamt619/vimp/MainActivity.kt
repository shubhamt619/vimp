package io.github.shubhamt619.vimp

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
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
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity(), MediaHostApi, BrandHostApi, ExportHostApi, PlayerHostApi {
    private val scope = MainScope()
    private val previewReaders = Dispatchers.IO.limitedParallelism(2)
    private var shareApi: ShareFlutterApi? = null
    private var initialShare: MediaBatch? = null
    private var exportApi: ExportFlutterApi? = null
    private var playerApi: PlayerFlutterApi? = null
    private var player: VideoPlayer? = null

    /** Goes up with each close, so that a video closed while it opens stays closed. */
    private var closedVideos = 0
    private var pendingPick: CompletableDeferred<List<Uri>>? = null
    private var pendingPermission: CompletableDeferred<Boolean>? = null
    private val logos by lazy { BrandLogos(applicationContext) }
    private val choices by lazy { BrandChoices(applicationContext) }
    private val gallery by lazy { Gallery(applicationContext) }
    private val notifications by lazy { SaveNotifications(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Turning the phone or returning from the recent apps list must not repeat an old share.
        val fromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !fromHistory) initialShare = readShare(intent)
        super.onCreate(savedInstanceState)
        scope.launch(Dispatchers.IO) { Saves.removeLeftovers(applicationContext) }
        scope.launch { Saves.status.filterNotNull().collect(::showStatus) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MediaHostApi.setUp(messenger, this)
        BrandHostApi.setUp(messenger, this)
        ExportHostApi.setUp(messenger, this)
        PlayerHostApi.setUp(messenger, this)
        shareApi = ShareFlutterApi(messenger)
        exportApi = ExportFlutterApi(messenger)
        playerApi = PlayerFlutterApi(messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MediaHostApi.setUp(messenger, null)
        BrandHostApi.setUp(messenger, null)
        ExportHostApi.setUp(messenger, null)
        PlayerHostApi.setUp(messenger, null)
        closeVideo()
        shareApi = null
        exportApi = null
        playerApi = null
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

    override fun onStart() {
        super.onStart()
        Saves.appVisible = true
        notifications.removeResult()
    }

    /** Also when the share list opens on top. */
    override fun onPause() {
        player?.pause()
        super.onPause()
    }

    override fun onStop() {
        Saves.appVisible = false
        super.onStop()
    }

    override fun onDestroy() {
        scope.cancel()
        pendingPick?.complete(emptyList())
        pendingPermission?.complete(false)
        super.onDestroy()
    }

    override fun takeInitialShare(): MediaBatch? = initialShare.also { initialShare = null }

    override suspend fun pickMedia(): MediaBatch? =
        pick(mediaPicker()).takeIf { it.isNotEmpty() }?.let { batchOf(it, null) }

    override suspend fun loadBrand(): Brand = withContext(Dispatchers.IO) { brand() }

    private fun brand() = Brand(
        logo = logos.picture(LogoSlot.MAIN),
        lightVideoLogo = logos.picture(LogoSlot.LIGHT_VIDEOS),
        choices = choices.load(),
    )

    override suspend fun pickLogo(slot: LogoSlot): LogoPick? {
        val uri = pick(picturePicker()).firstOrNull() ?: return null
        return withContext(Dispatchers.IO) {
            val problem = logos.add(slot, uri)
            LogoPick(brand = brand(), problem = problem)
        }
    }

    override suspend fun removeLogo(slot: LogoSlot): Brand = withContext(Dispatchers.IO) {
        logos.remove(slot)
        brand()
    }

    override suspend fun setChoices(choices: Choices) = withContext(Dispatchers.IO) {
        this@MainActivity.choices.save(choices)
    }

    override suspend fun checkSave(items: List<MediaItem>): SaveCheck {
        if (!canSave()) return SaveCheck(ExportOutcome.NO_STORAGE_PERMISSION, 0)
        return withContext(Dispatchers.IO) { SaveChecker(applicationContext, gallery).check(items) }
    }

    override fun startSave(items: List<MediaItem>, choices: Choices) {
        Saves.start(this, items, choices)
        if (items.any { it.kind == MediaKind.VIDEO }) askForNotifications()
    }

    override fun saveStatus(): SaveStatus? = Saves.status.value

    override fun cancelSave() = Saves.cancel(this)

    override fun clearSave() = Saves.clear()

    override suspend fun openVideo(uri: String): PlayerVideo? {
        closeVideo()
        val closed = closedVideos
        val video = Uri.parse(uri)
        val info = try {
            withContext(Dispatchers.IO) { readVideo(applicationContext, video, VideoInfo::of) }
        } catch (error: UnreadableVideo) {
            Log.w(TAG, "Video can't be played", error)
            return null
        }
        if (closed != closedVideos) return null
        val textures = checkNotNull(flutterEngine).renderer
        val opened = VideoPlayer(applicationContext, textures, video, scope, ::showPlayer)
        player = opened
        return PlayerVideo(
            textureId = opened.textureId,
            width = info.width.toLong(),
            height = info.height.toLong(),
            durationMs = info.durationMs,
        )
    }

    override fun play() {
        player?.play()
    }

    override fun pause() {
        player?.pause()
    }

    override fun seekTo(positionMs: Long) {
        player?.seekTo(positionMs)
    }

    override fun closeVideo() {
        closedVideos++
        player?.release()
        player = null
    }

    private fun showPlayer(status: PlayerStatus) {
        scope.launch {
            try {
                playerApi?.onPlayerStatus(status)
            } catch (error: FlutterError) {
                // The user has just left the video.
                Log.w(TAG, "Player status not delivered", error)
            }
        }
    }

    /** Asks once, when it first makes sense. The save doesn't wait for the answer. */
    private fun askForNotifications() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val permission = Manifest.permission.POST_NOTIFICATIONS
        val asked = getPreferences(MODE_PRIVATE)
        if (asked.getBoolean(permission, false)) return
        if (checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) return
        asked.edit().putBoolean(permission, true).apply()
        requestPermissions(arrayOf(permission), NOTIFICATION_REQUEST)
    }

    override fun shareSaved(items: List<MediaItem>) {
        val uris = ArrayList(items.map { Uri.parse(it.uri) })
        val send = if (uris.size == 1) {
            Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, uris.first())
        } else {
            Intent(Intent.ACTION_SEND_MULTIPLE)
                .putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
        }
        send.type = when (items.map { it.kind }.distinct().singleOrNull()) {
            MediaKind.VIDEO -> "video/mp4"
            MediaKind.PHOTO -> "image/jpeg"
            null -> "*/*"
        }
        send.clipData = ClipData.newRawUri(null, uris.first()).apply {
            uris.drop(1).forEach { addItem(ClipData.Item(it)) }
        }
        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val vimp = arrayOf(ComponentName(this, MainActivity::class.java))
        startActivity(
            Intent.createChooser(send, null).putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, vimp),
        )
    }

    private suspend fun showStatus(status: SaveStatus) {
        try {
            exportApi?.onSaveStatus(status)
        } catch (error: FlutterError) {
            // The app is still starting. It asks for the status itself when it is ready.
            Log.w(TAG, "Status not delivered", error)
        }
    }

    /**
     * Android 9 and older ask the user before an app may save to the gallery. Android 8 opens
     * storage only to apps that may read as well as write. Both share one question.
     */
    private suspend fun canSave(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) return true
        val needed = arrayOf(
            Manifest.permission.READ_EXTERNAL_STORAGE,
            Manifest.permission.WRITE_EXTERNAL_STORAGE,
        )
        if (needed.all { checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }) return true
        pendingPermission?.complete(false)
        val answer = CompletableDeferred<Boolean>()
        pendingPermission = answer
        requestPermissions(needed, PERMISSION_REQUEST)
        return answer.await()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        pendingPermission?.complete(granted)
        pendingPermission = null
    }

    /** Opens a picker. The list is empty if the user goes back. */
    private suspend fun pick(picker: Intent): List<Uri> {
        pendingPick?.complete(emptyList())
        val pick = CompletableDeferred<List<Uri>>()
        pendingPick = pick
        @Suppress("DEPRECATION")
        startActivityForResult(picker, PICK_REQUEST)
        return pick.await()
    }

    @Deprecated("FlutterActivity has no replacement for this yet.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val uris = if (resultCode == Activity.RESULT_OK) data?.pickedUris() else null
        pendingPick?.complete(uris.orEmpty())
        pendingPick = null
    }

    override suspend fun loadPreview(uri: String, kind: MediaKind, maxSize: Long): ByteArray? =
        preview { load(Uri.parse(uri), kind, maxSize.toInt()) }

    override suspend fun loadLogoPreview(item: MediaItem, maxSize: Long): LogoPreview? =
        preview { loadWithLogo(Uri.parse(item.uri), item.kind, maxSize.toInt(), logos.pair()) }

    private suspend fun <T> preview(load: MediaPreviews.() -> T): T? =
        withContext(previewReaders) {
            try {
                MediaPreviews(applicationContext).load()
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

    private fun mediaPicker(): Intent =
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

    /** Shows every kind of picture, so that a JPG logo gets an explanation instead of being hidden. */
    private fun picturePicker(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("image/*")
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
        const val PERMISSION_REQUEST = 2
        const val NOTIFICATION_REQUEST = 3
    }
}
