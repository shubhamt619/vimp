package io.github.shubhamt619.vimp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LogoTest {
    private fun spot(width: Int, height: Int, placement: LogoPlacement) =
        LogoLayout.spot(width, height, logoWidth = 1000, logoHeight = 500, placement)

    @Test
    fun `puts the logo in each of the five places`() {
        // 18% of 1000 is 180, and the margin is 40.
        assertEquals(LogoSpot(40, 40, 180, 90), spot(1000, 2000, LogoPlacement.TOP_LEFT))
        assertEquals(LogoSpot(780, 40, 180, 90), spot(1000, 2000, LogoPlacement.TOP_RIGHT))
        assertEquals(LogoSpot(40, 1870, 180, 90), spot(1000, 2000, LogoPlacement.BOTTOM_LEFT))
        assertEquals(LogoSpot(410, 1870, 180, 90), spot(1000, 2000, LogoPlacement.BOTTOM_CENTRE))
        assertEquals(LogoSpot(780, 1870, 180, 90), spot(1000, 2000, LogoPlacement.BOTTOM_RIGHT))
    }

    @Test
    fun `the logo takes the same share of 720p, 1080p and 4K, either way up`() {
        for (short in listOf(720, 1080, 2160)) {
            val long = short * 16 / 9
            for ((width, height) in listOf(short to long, long to short, short to short)) {
                val spot = spot(width, height, LogoPlacement.BOTTOM_RIGHT)
                assertEquals(0.18, spot.width.toDouble() / short, 0.001)
                assertEquals(0.04, (width - spot.left - spot.width).toDouble() / short, 0.001)
            }
        }
    }

    @Test
    fun `each size keeps its share and its margin`() {
        val shares = LogoSize.entries.map { size ->
            val spot = LogoLayout.spot(1000, 1000, 500, 500, LogoPlacement.BOTTOM_RIGHT, size)
            assertEquals(960, spot.left + spot.width)
            assertEquals(960, spot.top + spot.height)
            spot.width
        }
        assertEquals(listOf(180, 360, 450, 720), shares)
    }

    @Test
    fun `an intro has the logo in the middle`() {
        fun middle(size: SceneLogoSize) = LogoLayout.middle(1000, 2000, 1000, 500, size)
        assertEquals(LogoSpot(320, 910, 360, 180), middle(SceneLogoSize.X2))
        assertEquals(LogoSpot(230, 865, 540, 270), middle(SceneLogoSize.X3))
        assertEquals(LogoSpot(50, 775, 900, 450), middle(SceneLogoSize.X5))
    }

    @Test
    fun `a tall logo is measured by its height`() {
        val spot = LogoLayout.spot(1000, 1000, 200, 800, LogoPlacement.TOP_LEFT)
        assertEquals(LogoSpot(40, 40, 45, 180), spot)
    }

    private fun scan(vararg rows: String) = LogoScan().apply {
        rows.forEachIndexed { y, row ->
            addRow(y, IntArray(row.length) { if (row[it] == '#') 0xFF000000.toInt() else 0 })
        }
    }

    @Test
    fun `finds the visible part of a logo`() {
        val scan = scan("......", "..#.#.", "...#..", "......")
        assertEquals(listOf(2, 1, 3, 2), listOf(scan.left, scan.top, scan.width, scan.height))
        assertFalse(scan.isSolid)
        assertFalse(scan.isEmpty)
    }

    @Test
    fun `a solid box is not a see-through logo, even with empty space around it`() {
        assertTrue(scan("####", "####").isSolid)
        assertTrue(scan("......", ".####.", ".####.", "......").isSolid)
    }

    @Test
    fun `an empty picture has nothing to show`() {
        val scan = scan("...", "...")
        assertTrue(scan.isEmpty)
        assertFalse(scan.isSolid)
    }

    @Test
    fun `recognises PNG files by their contents`() {
        val png = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0)
        val jpg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte(), 0, 0, 0, 0, 0)
        assertTrue(BrandLogos.isPng(png))
        assertFalse(BrandLogos.isPng(jpg))
    }

    @Test
    fun `only photos over 32 megapixels are made smaller`() {
        val most = 32_000_000L
        assertEquals(1, PhotoExporter.sampleSize(4080, 3060, most))
        assertEquals(1, PhotoExporter.sampleSize(6000, 4000, most))
        assertEquals(2, PhotoExporter.sampleSize(8160, 6120, most))
        assertEquals(4, PhotoExporter.sampleSize(16320, 12240, most))
    }
}
