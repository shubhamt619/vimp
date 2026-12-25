package io.github.shubhamt619.vimp

import org.junit.Assert.assertEquals
import org.junit.Test

class VideoEngineTest {
    @Test
    fun reportsThePinnedMedia3VersionAndTheAndroidVersion() {
        val info = VideoEngine(androidSdk = 26).getEngineInfo()

        assertEquals(EngineInfo(media3Version = "1.11.2", androidSdk = 26), info)
    }
}
