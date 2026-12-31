package io.github.shubhamt619.vimp

import android.content.Context
import android.net.Uri
import android.util.Log
import android.view.Surface
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Plays a finished video with sound, inside a Flutter screen. Call it from the main thread. */
class VideoPlayer(
    context: Context,
    textures: TextureRegistry,
    uri: Uri,
    private val scope: CoroutineScope,
    private val onStatus: (PlayerStatus) -> Unit,
) : Player.Listener {
    // A SurfaceTexture, because it also turns sideways videos upright.
    private val texture = textures.createSurfaceTexture()
    private val surface = Surface(texture.surfaceTexture())
    private var ticking: Job? = null
    private val player = ExoPlayer.Builder(context).build().apply {
        val movie = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .build()
        setAudioAttributes(movie, true)
        // Unplugging the headphones must not play the video out loud.
        setHandleAudioBecomingNoisy(true)
        setVideoSurface(surface)
        setMediaItem(Media3Item.fromUri(uri))
        addListener(this@VideoPlayer)
        prepare()
    }

    val textureId get() = texture.id()

    fun play() = player.play()

    fun pause() = player.pause()

    fun seekTo(positionMs: Long) {
        player.seekTo(positionMs)
        report()
    }

    fun release() {
        ticking?.cancel()
        player.release()
        surface.release()
        texture.release()
    }

    override fun onIsPlayingChanged(isPlaying: Boolean) {
        ticking?.cancel()
        report()
        if (!isPlaying) return
        ticking = scope.launch {
            while (true) {
                delay(200)
                report()
            }
        }
    }

    override fun onPlaybackStateChanged(state: Int) {
        if (state != Player.STATE_ENDED) return
        // Ready to be played again from the start.
        player.pause()
        player.seekTo(0)
        report()
    }

    override fun onPlayerError(error: PlaybackException) {
        Log.w("Vimp", "Video can't be played", error)
        report()
    }

    private fun report() = onStatus(
        PlayerStatus(
            playing = player.isPlaying,
            positionMs = player.currentPosition,
            failed = player.playerError != null,
        ),
    )
}
