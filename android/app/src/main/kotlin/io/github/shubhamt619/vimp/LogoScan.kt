package io.github.shubhamt619.vimp

import kotlin.math.max
import kotlin.math.min

/** Finds the visible part of a logo, one row of ARGB pixels at a time. */
class LogoScan {
    var left = Int.MAX_VALUE
        private set
    var top = Int.MAX_VALUE
        private set
    private var right = -1
    private var bottom = -1
    private var visible = 0L

    val width get() = max(0, right - left + 1)
    val height get() = max(0, bottom - top + 1)
    val isEmpty get() = right < 0

    /** True if almost nothing inside the visible part can be seen through. */
    val isSolid get() = !isEmpty && visible > width.toLong() * height * MOST

    fun addRow(y: Int, pixels: IntArray) {
        for (x in pixels.indices) {
            if (pixels[x] ushr 24 < FAINTEST) continue
            visible++
            left = min(left, x)
            right = max(right, x)
            top = min(top, y)
            bottom = y
        }
    }

    private companion object {
        const val FAINTEST = 16

        /** An app icon with rounded corners is about 97% solid, and is allowed. */
        const val MOST = 0.99
    }
}
