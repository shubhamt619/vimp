package io.github.shubhamt619.vimp

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import kotlin.math.abs
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeNotNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/** Saves real videos and looks at the pictures in them. The videos are 2 seconds of plain blue. */
@RunWith(AndroidJUnit4::class)
class SaveVideoTest {
    private val tools = InstrumentationRegistry.getInstrumentation()
    private val context = tools.targetContext
    private val logo = File(context.filesDir, "brand/logo.png")
    private val saved = mutableListOf<Uri>()

    /** A green disc. */
    @Before
    fun addLogo() {
        logo.parentFile!!.mkdirs()
        val picture = Bitmap.createBitmap(1000, 1000, Bitmap.Config.ARGB_8888)
        Canvas(picture).drawCircle(500f, 500f, 500f, Paint().apply { color = Color.GREEN })
        logo.outputStream().use { picture.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    @After
    fun tidy() {
        logo.delete()
        saved.forEach { context.contentResolver.delete(it, null, null) }
    }

    private fun save(
        video: String,
        animation: SceneAnimation,
        intro: Boolean = true,
        outro: Boolean = true,
        look: (MediaMetadataRetriever) -> Unit,
    ) {
        val source = File(context.cacheDir, video)
        tools.context.assets.open(video).use { from -> source.outputStream().use(from::copyTo) }
        val choices = Choices(
            placement = LogoPlacement.BOTTOM_RIGHT,
            size = LogoSize.X4,
            logo = true,
            intro = intro,
            outro = outro,
            scene = SceneStyle(SceneColour.MAROON, SceneLogoSize.X2, animation, 1),
        )
        val exporter = VideoExporter(context, BrandLogos(context), Gallery(context))
        val result = runBlocking(Dispatchers.Main) {
            exporter.export(Uri.fromFile(source), choices) {}
        }
        assertEquals(ExportOutcome.SAVED, result.outcome)
        val uri = Uri.parse(result.uri)
        saved += uri
        readVideo(context, uri, look)
    }

    /** Checks one point, given as shares of the width and height. */
    private fun MediaMetadataRetriever.check(ms: Long, x: Float, y: Float, colour: Int) {
        val frame = getFrameAtTime(ms * 1000, MediaMetadataRetriever.OPTION_CLOSEST)!!
        val found = frame.getPixel((frame.width * x).toInt(), (frame.height * y).toInt())
        val far = listOf<(Int) -> Int>(Color::red, Color::green, Color::blue)
            .maxOf { abs(it(found) - it(colour)) }
        assertTrue("At $ms ms, $x, $y: ${Integer.toHexString(found)}", far < 60)
    }

    @Test
    fun addsIntroLogoAndOutro() = save("blue.mp4", SceneAnimation.FADE) {
        val info = VideoInfo.of(it)
        assertEquals(360 to 640, info.width to info.height)
        assertTrue("Lasts ${info.durationMs}", abs(info.durationMs - 4000) < 150)
        assertTrue(info.hasSound)
        it.check(0, 0.1f, 0.1f, Color.BLACK)
        it.check(600, 0.1f, 0.1f, MAROON)
        it.check(600, 0.5f, 0.5f, Color.GREEN)
        it.check(2000, 0.1f, 0.1f, Color.BLUE)
        // The logo is 72% of the width, so its middle is 40% from the right.
        it.check(2000, 0.6f, 0.775f, 0xFF00D926.toInt())
        it.check(3600, 0.1f, 0.1f, MAROON)
        it.check(3600, 0.5f, 0.5f, Color.GREEN)
    }

    /** Not the black start of the intro. */
    @Test
    fun previewShowsTheVideo() {
        save("blue.mp4", SceneAnimation.FADE) {}
        val picture = MediaPreviews(context).load(saved.last(), MediaKind.VIDEO, 240)
        val frame = BitmapFactory.decodeByteArray(picture, 0, picture.size)
        val found = frame.getPixel(frame.width / 10, frame.height / 10)
        assertTrue(Integer.toHexString(found), Color.blue(found) > 195 && Color.red(found) < 60)
    }

    @Test
    fun addsOnlyTheOutro() = save("blue.mp4", SceneAnimation.POP, intro = false) {
        assertTrue(abs(VideoInfo.of(it).durationMs - 3000) < 150)
        it.check(300, 0.1f, 0.1f, Color.BLUE)
        it.check(2600, 0.1f, 0.1f, MAROON)
    }

    @Test
    fun slidesUpFromBelow() = save("blue.mp4", SceneAnimation.SLIDE_UP, outro = false) {
        it.check(100, 0.5f, 0.1f, Color.BLACK)
        it.check(100, 0.1f, 0.9f, MAROON)
    }

    @Test
    fun slidesAcrossFromTheRight() = save("blue.mp4", SceneAnimation.SLIDE_ACROSS, outro = false) {
        it.check(100, 0.1f, 0.5f, Color.BLACK)
        it.check(100, 0.9f, 0.1f, MAROON)
    }

    /** Real HDR video. An emulator without a 10-bit decoder can't open it, so try a phone too. */
    @Test
    fun joinsAnHdrVideo() {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_HEVC, 360, 640).apply {
            setInteger(
                MediaFormat.KEY_PROFILE,
                MediaCodecInfo.CodecProfileLevel.HEVCProfileMain10,
            )
        }
        assumeNotNull(MediaCodecList(MediaCodecList.REGULAR_CODECS).findDecoderForFormat(format))
        joinsHdr("blue-hdr.mp4")
    }

    /** Marked as HDR but with ordinary pictures, so every device can open it and has to convert it. */
    @Test
    fun joinsAVideoMarkedAsHdr() = joinsHdr("blue-hdr-8-bit.mp4")

    private fun joinsHdr(video: String) = save(video, SceneAnimation.ZOOM) {
        assertTrue(abs(VideoInfo.of(it).durationMs - 4000) < 150)
        it.check(600, 0.1f, 0.1f, MAROON)
        it.check(3600, 0.1f, 0.1f, MAROON)
    }

    private companion object {
        const val MAROON = 0xFF4E0D1A.toInt()
    }
}
