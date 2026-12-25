# R8 merges some Media3 export classes with others. The merged code refers to
# android.media.metrics.LogSessionId, which only exists on Android 12 and later,
# so saving a video fails on older phones. Keeping the classes apart prevents it.
# Debug builds don't use R8, so check changes here with a release build on Android 11 or older.
-keep,allowshrinking,allowobfuscation class androidx.media3.transformer.** { *; }
