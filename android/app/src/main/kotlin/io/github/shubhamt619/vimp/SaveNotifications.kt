package io.github.shubhamt619.vimp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.SystemClock

/** What the user sees about a save while the app is closed. Works silently if they are refused. */
class SaveNotifications(private val context: Context) {
    private val manager = context.getSystemService(NotificationManager::class.java)
    private var shown = 0L
    private var shownItem = -1

    init {
        manager.createNotificationChannels(
            listOf(
                NotificationChannel(
                    SAVING,
                    context.getString(R.string.channel_saving),
                    NotificationManager.IMPORTANCE_LOW,
                ).apply { setShowBadge(false) },
                NotificationChannel(
                    FINISHED,
                    context.getString(R.string.channel_finished),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            ),
        )
    }

    fun progress(status: SaveStatus): Notification {
        val total = status.items.size
        val title = if (total == 1) {
            context.getString(R.string.saving_one)
        } else {
            context.getString(R.string.saving_many, status.results.size + 1, total)
        }
        val cancel = PendingIntent.getService(
            context,
            0,
            SaveService.cancelIntent(context),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = builder(SAVING)
            .setContentTitle(title)
            .setProgress(100, status.percent.toInt(), false)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .addAction(
                Notification.Action.Builder(
                    null as Icon?,
                    context.getString(R.string.cancel),
                    cancel,
                ).build(),
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    /** Android drops notifications that change too often, so this skips some. */
    fun showProgress(status: SaveStatus) {
        val now = SystemClock.elapsedRealtime()
        if (status.results.size == shownItem && now - shown < 1000) return
        shown = now
        shownItem = status.results.size
        manager.notify(PROGRESS, progress(status))
    }

    fun showResult(status: SaveStatus) {
        val saved = status.results.count { it.outcome == ExportOutcome.SAVED }
        val (title, text) = when (saved) {
            0 -> R.string.not_saved to R.string.tap_to_see_why
            status.items.size -> R.string.saved to R.string.tap_to_share
            else -> R.string.partly_saved to R.string.tap_to_see
        }
        val notification = builder(FINISHED)
            .setContentTitle(
                if (saved == 0 || saved == status.items.size) {
                    context.getString(title)
                } else {
                    context.getString(title, saved, status.items.size)
                },
            )
            .setContentText(context.getString(text))
            .setAutoCancel(true)
            .build()
        manager.notify(RESULT, notification)
    }

    fun removeResult() = manager.cancel(RESULT)

    private fun builder(channel: String): Notification.Builder {
        val open = PendingIntent.getActivity(
            context,
            0,
            // The same as tapping the app's icon, so a save that is on screen stays there.
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(context.getColor(R.color.ink))
            .setContentIntent(open)
    }

    companion object {
        const val PROGRESS = 1
        private const val RESULT = 2
        private const val SAVING = "saving"
        private const val FINISHED = "finished"
    }
}
