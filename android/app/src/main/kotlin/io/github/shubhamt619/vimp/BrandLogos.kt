package io.github.shubhamt619.vimp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import kotlin.math.max
import kotlin.math.roundToInt

/** The user's logos and where they go, kept in the app's private storage. Slow, so call it away from the main thread. */
class BrandLogos(private val context: Context) {
    private val folder = File(context.filesDir, "brand")
    private val choices by lazy { context.getSharedPreferences("brand", Context.MODE_PRIVATE) }

    fun brand() = Brand(
        logo = file(LogoSlot.MAIN).bytesOrNull(),
        lightVideoLogo = file(LogoSlot.LIGHT_VIDEOS).bytesOrNull(),
        placement = placement,
    )

    /** Where the user last put the logo. */
    var placement: LogoPlacement
        get() {
            val name = choices.getString(PLACEMENT, null)
            return LogoPlacement.entries.find { it.name == name } ?: LogoPlacement.BOTTOM_RIGHT
        }
        set(value) = choices.edit().putString(PLACEMENT, value.name).apply()

    /** Returns null until there is a main logo. */
    fun pair(): LogoPair? =
        bitmap(LogoSlot.MAIN)?.let { LogoPair(it, bitmap(LogoSlot.LIGHT_VIDEOS)) }

    private fun bitmap(slot: LogoSlot): Bitmap? =
        file(slot).takeIf(File::exists)?.let { BitmapFactory.decodeFile(it.path) }

    fun remove(slot: LogoSlot) {
        file(slot).delete()
    }

    /** Checks and stores a logo. Returns what is wrong with it, or null if it was stored. */
    fun add(slot: LogoSlot, uri: Uri): LogoProblem? {
        val bytes = try {
            read(uri) ?: return LogoProblem.FILE_TOO_BIG
        } catch (_: IOException) {
            return LogoProblem.UNREADABLE
        } catch (_: SecurityException) {
            return LogoProblem.UNREADABLE
        }
        if (!isPng(bytes)) return LogoProblem.NOT_PNG

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val longest = max(bounds.outWidth, bounds.outHeight)
        when {
            longest <= 0 -> return LogoProblem.UNREADABLE
            longest < SMALLEST -> return LogoProblem.TOO_SMALL
            longest > LARGEST -> return LogoProblem.TOO_LARGE
        }

        val picture = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            ?: return LogoProblem.UNREADABLE
        val scan = scan(picture)
        when {
            scan.isEmpty -> return LogoProblem.MOSTLY_EMPTY
            scan.isSolid -> return LogoProblem.SOLID_BACKGROUND
            max(scan.width, scan.height) < SMALLEST_VISIBLE -> return LogoProblem.MOSTLY_EMPTY
        }
        val trimmed = Bitmap.createBitmap(picture, scan.left, scan.top, scan.width, scan.height)
        store(slot, trimmed.fitInside(STORED))
        return null
    }

    /** Writes a new file first, so a failure can't damage the logo already there. */
    private fun store(slot: LogoSlot, logo: Bitmap) {
        folder.mkdirs()
        val new = File(folder, "new.png")
        try {
            new.outputStream().use { logo.compress(Bitmap.CompressFormat.PNG, 100, it) }
            if (!new.renameTo(file(slot))) throw IOException("Logo not stored")
        } finally {
            new.delete()
        }
    }

    /** Returns null if the file is larger than allowed. */
    private fun read(uri: Uri): ByteArray? {
        val input = context.contentResolver.openInputStream(uri) ?: throw IOException("No file")
        return input.use {
            val bytes = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = it.read(buffer)
                if (count < 0) break
                bytes.write(buffer, 0, count)
                if (bytes.size() > MOST_BYTES) return null
            }
            bytes.toByteArray()
        }
    }

    private fun scan(picture: Bitmap): LogoScan {
        val scan = LogoScan()
        val row = IntArray(picture.width)
        for (y in 0 until picture.height) {
            picture.getPixels(row, 0, row.size, 0, y, row.size, 1)
            scan.addRow(y, row)
        }
        return scan
    }

    private fun file(slot: LogoSlot) = File(
        folder,
        when (slot) {
            LogoSlot.MAIN -> "logo.png"
            LogoSlot.LIGHT_VIDEOS -> "logo-light-videos.png"
        },
    )

    private fun File.bytesOrNull(): ByteArray? = takeIf(File::exists)?.readBytes()

    companion object {
        private const val PLACEMENT = "placement"
        private const val SMALLEST = 800
        private const val LARGEST = 4000
        private const val MOST_BYTES = 10 * 1024 * 1024

        /** The logo is at most 194 pixels on a 1080p video. Anything smaller would look blurred. */
        private const val SMALLEST_VISIBLE = 200
        private const val STORED = 1000

        private val PNG_START = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)

        fun isPng(bytes: ByteArray) =
            bytes.size > PNG_START.size && PNG_START.indices.all { bytes[it] == PNG_START[it] }
    }
}

private fun Bitmap.fitInside(size: Int): Bitmap {
    val scale = size.toFloat() / max(width, height)
    if (scale >= 1) return this
    return scaledTo(
        (width * scale).roundToInt().coerceAtLeast(1),
        (height * scale).roundToInt().coerceAtLeast(1),
    )
}

/** Shrinks in steps of at most half, which keeps thin lines smooth. */
fun Bitmap.scaledTo(toWidth: Int, toHeight: Int): Bitmap {
    var step = this
    while (step.width >= toWidth * 2 && step.height >= toHeight * 2) {
        step = Bitmap.createScaledBitmap(step, step.width / 2, step.height / 2, true)
    }
    return Bitmap.createScaledBitmap(step, toWidth, toHeight, true)
}
