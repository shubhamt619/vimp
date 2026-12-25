package io.github.shubhamt619.vimp

/** Sorts shared files into videos, photos and files Vimp can't use. */
object MediaBatches {
    /**
     * Only content:// addresses are accepted. A file:// address could point another app's share at
     * Vimp's own private files.
     */
    fun from(uris: List<String>, typeOf: (String) -> String?): MediaBatch {
        val items = uris.distinct().mapNotNull { uri ->
            kindOf(typeOf(uri))
                ?.takeIf { uri.startsWith("content://") }
                ?.let { MediaItem(uri = uri, kind = it) }
        }
        return MediaBatch(items = items, skipped = (uris.distinct().size - items.size).toLong())
    }

    private fun kindOf(mimeType: String?): MediaKind? = when {
        mimeType == null -> null
        mimeType.startsWith("video/") -> MediaKind.VIDEO
        mimeType.startsWith("image/") -> MediaKind.PHOTO
        else -> null
    }
}
