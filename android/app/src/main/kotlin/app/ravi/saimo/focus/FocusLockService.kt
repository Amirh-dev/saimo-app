package app.ravi.saimo.focus

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import app.ravi.saimo.MainActivity
import app.ravi.saimo.R

/**
 * Watches which app is in front while a session runs and covers the locked
 * ones (LockCover). Runs only while there is something to lock.
 */
class FocusLockService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val cover by lazy { LockCover(this) }
    private var apps: Set<String> = emptySet()
    private var homes: Set<String> = emptySet()
    private var front: String? = null
    private var checkedUntil = 0L

    private val check = object : Runnable {
        override fun run() {
            apps = FocusSession.lockedApps(this@FocusLockService)
            if (apps.isEmpty()) {
                // Time is up (or nothing is locked any more).
                FocusSession.endIfOver(this@FocusLockService)
                stopSelf()
                return
            }
            val screenOn = (getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
            if (screenOn) look()
            handler.postDelayed(this, if (screenOn) 500L else 3000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            } else {
                0
            }
            ServiceCompat.startForeground(this, NOTIFICATION, notification(), type)
        } catch (_: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }
        homes = AppCatalog.homes(this)
        handler.removeCallbacks(check)
        handler.post(check)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(check)
        cover.hide()
        super.onDestroy()
    }

    private fun look() {
        val now = System.currentTimeMillis()
        // The first look goes back an hour, to find an app opened before.
        val from = if (checkedUntil == 0L) now - 3_600_000L else checkedUntil
        checkedUntil = now
        var opened: String? = null
        try {
            val stats = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val events = stats.queryEvents(from, now) ?: return
            val event = UsageEvents.Event()
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                // ACTIVITY_RESUMED has the same value from Android 10.
                @Suppress("DEPRECATION")
                if (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND && event.packageName !in dialogs) {
                    opened = event.packageName
                }
            }
        } catch (_: Exception) {
            return
        }
        if (opened != null) front = opened
        val app = front ?: return
        if (app in apps) {
            if (!cover.isShown || opened != null) {
                cover.show(AppCatalog.label(this, app))
                // Behind the cover the app goes away, so a video stops too.
                goHome()
            }
        } else if (cover.isShown && app !in homes) {
            // A call or another allowed app came forward.
            cover.hide()
        }
    }

    private fun goHome() {
        try {
            startActivity(
                Intent(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_HOME)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } catch (_: Exception) {
        }
    }

    private fun notification(): Notification {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "قفل برنامه‌ها", NotificationManager.IMPORTANCE_LOW).apply {
                    setShowBadge(false)
                },
            )
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_notification)
            .setContentTitle("قفل برنامه‌ها روشنه")
            .setContentText("برنامه‌هایی که انتخاب کردی فعلاً قفلن.")
            .setContentIntent(open)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }

    companion object {
        private const val NOTIFICATION = 7302
        private const val CHANNEL = "focus_lock_channel"

        /** Permission questions sit on top of an app that is still in front. */
        private val dialogs = setOf(
            "com.google.android.permissioncontroller",
            "com.android.permissioncontroller",
            "com.lbe.security.miui",
        )
    }
}
