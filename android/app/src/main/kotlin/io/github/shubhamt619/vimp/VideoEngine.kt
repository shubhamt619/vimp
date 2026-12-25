package io.github.shubhamt619.vimp

import android.os.Build
import androidx.annotation.OptIn
import androidx.media3.common.MediaLibraryInfo
import androidx.media3.common.util.UnstableApi

/** Answers calls from the Flutter screens. */
class VideoEngine(private val androidSdk: Int = Build.VERSION.SDK_INT) : EngineHostApi {
    @OptIn(UnstableApi::class)
    override fun getEngineInfo() =
        EngineInfo(media3Version = MediaLibraryInfo.VERSION, androidSdk = androidSdk.toLong())
}
