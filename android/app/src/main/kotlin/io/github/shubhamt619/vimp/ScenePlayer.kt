package io.github.shubhamt619.vimp

import android.content.Context
import android.net.Uri
import android.view.Surface
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.view.TextureRegistry

/** Plays part of a video over and over, inside a Flutter screen. Call it from the main thread. */
class ScenePlayer(context: Context, textures: TextureRegistry, private val uri: Uri) {
    // A SurfaceTexture, because it also turns sideways videos upright.
    private val texture = textures.createSurfaceTexture()
    private val surface = Surface(texture.surfaceTexture())
    private val player = ExoPlayer.Builder(context).build().apply {
        val movie = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .build()
        setAudioAttributes(movie, true)
        setVideoSurface(surface)
        repeatMode = Player.REPEAT_MODE_ONE
    }

    val textureId get() = texture.id()

    fun play(startMs: Long, lengthMs: Long) {
        val part = Media3Item.ClippingConfiguration.Builder()
            .setStartPositionMs(startMs)
            .setEndPositionMs(startMs + lengthMs)
            .build()
        player.setMediaItem(Media3Item.Builder().setUri(uri).setClippingConfiguration(part).build())
        player.prepare()
        player.play()
    }

    fun pause() = player.pause()

    fun resume() = player.play()

    fun release() {
        player.release()
        surface.release()
        texture.release()
    }
}
