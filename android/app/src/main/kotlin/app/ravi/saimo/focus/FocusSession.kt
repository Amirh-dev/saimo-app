package app.ravi.saimo.focus

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat

/**
 * One study or exam session: the phone on Do Not Disturb and, if the student
 * chose to, some apps locked (FocusLockService).
 *
 * What was changed is kept on disk and an alarm ends the session at [start]'s
 * end time, so a phone is never left silent when the app is killed midway.
 */
object FocusSession {
    private const val PREFS = "saimo_focus"
    private const val ACTIVE = "active"
    private const val SILENCED = "silenced"
    private const val UNTIL = "until"
    private const val APPS = "apps"
    private const val LET_THROUGH = "let_through"

    /** Sound is back just before the timer-end notification rings. */
    private const val LEAD_MS = 1500L

    /** The least Android 12+ lets an alarm without permission drift. */
    private const val WINDOW_MS = 600_000L

    private val handler = Handler(Looper.getMainLooper())
    private val ending = Any()

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun notifications(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    fun lockedApps(context: Context): Set<String> =
        if (isLive(context)) prefs(context).getStringSet(APPS, emptySet()).orEmpty().toSet() else emptySet()

    private fun isLive(context: Context): Boolean =
        prefs(context).getBoolean(ACTIVE, false) && System.currentTimeMillis() < until(context)

    private fun until(context: Context): Long = prefs(context).getLong(UNTIL, 0)

    /** Starts the session, or changes the running one. */
    fun start(context: Context, quiet: Boolean, apps: Set<String>, until: Long) {
        if (until - LEAD_MS <= System.currentTimeMillis()) {
            stop(context)
            return
        }
        prefs(context).edit()
            .putBoolean(ACTIVE, true)
            .putLong(UNTIL, until)
            .putStringSet(APPS, apps)
            .commit()
        if (quiet) silence(context) else restoreSound(context)
        scheduleEnd(context, until - LEAD_MS)
        applyLock(context, apps)
    }

    fun stop(context: Context) {
        restoreSound(context)
        prefs(context).edit().putBoolean(ACTIVE, false).remove(APPS).commit()
        handler.removeCallbacksAndMessages(ending)
        alarms(context).cancel(endIntent(context, 0))
        alarms(context).cancel(endIntent(context, 1))
        context.stopService(Intent(context, FocusLockService::class.java))
    }

    fun endIfOver(context: Context) {
        if (prefs(context).getBoolean(ACTIVE, false) && !isLive(context)) stop(context)
    }

    /** After a reboot or an update: alarms and services are gone. */
    fun recover(context: Context) {
        if (!prefs(context).getBoolean(ACTIVE, false)) return
        if (!isLive(context)) {
            stop(context)
            return
        }
        scheduleEnd(context, until(context) - LEAD_MS)
        applyLock(context, lockedApps(context))
    }

    private fun applyLock(context: Context, apps: Set<String>) {
        val service = Intent(context, FocusLockService::class.java)
        if (apps.isEmpty()) {
            context.stopService(service)
            return
        }
        try {
            ContextCompat.startForegroundService(context, service)
        } catch (_: Exception) {
            // Android refuses this from the background; the next start from
            // the open app locks them.
        }
    }

    // Priority only, with the phone's own rules for it: alarms and the
    // callers the student allows still ring. A phone already on Do Not
    // Disturb is left alone, and so is never switched back either.
    private fun silence(context: Context) {
        val manager = notifications(context)
        if (!manager.isNotificationPolicyAccessGranted) return
        if (prefs(context).getBoolean(SILENCED, false)) return
        if (manager.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL) return
        prefs(context).edit().putBoolean(SILENCED, true).commit()
        letOwnThrough(context)
        manager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
    }

    /**
     * Saimo's own notifications still sound while Saimo silences the phone
     * (Android 9+, where an app with this access may decide it). Only for the
     * session: on the student's own Do Not Disturb they stay quiet.
     */
    fun letOwnThrough(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        if (!prefs(context).getBoolean(SILENCED, false)) return
        val manager = notifications(context)
        if (!manager.isNotificationPolicyAccessGranted) return
        val changed = prefs(context).getStringSet(LET_THROUGH, emptySet()).orEmpty().toMutableSet()
        for (channel in manager.notificationChannels) {
            if (channel.importance < NotificationManager.IMPORTANCE_DEFAULT || channel.canBypassDnd()) continue
            changed += channel.id
            setBypass(manager, channel, true)
        }
        prefs(context).edit().putStringSet(LET_THROUGH, changed).commit()
    }

    private fun holdOwnBack(context: Context) {
        val changed = prefs(context).getStringSet(LET_THROUGH, emptySet()).orEmpty().toSet()
        if (changed.isEmpty() || Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return
        prefs(context).edit().remove(LET_THROUGH).commit()
        val manager = notifications(context)
        for (id in changed) manager.getNotificationChannel(id)?.let { setBypass(manager, it, false) }
    }

    private fun setBypass(manager: NotificationManager, channel: NotificationChannel, on: Boolean) {
        channel.setBypassDnd(on)
        manager.createNotificationChannel(channel)
    }

    fun restoreSound(context: Context) {
        if (!prefs(context).getBoolean(SILENCED, false)) return
        prefs(context).edit().putBoolean(SILENCED, false).commit()
        val manager = notifications(context)
        if (!manager.isNotificationPolicyAccessGranted) return
        // From Android 15 this only ends Saimo's own rule. Before that it is
        // the phone's one switch: if the student moved it meanwhile, keep it.
        if (Build.VERSION.SDK_INT >= 35 ||
            manager.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_PRIORITY
        ) {
            manager.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
        }
        holdOwnBack(context)
    }

    private fun alarms(context: Context) = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun endIntent(context: Context, code: Int): PendingIntent = PendingIntent.getBroadcast(
        context,
        code,
        Intent(context, FocusReceiver::class.java).setAction(FocusReceiver.END),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun scheduleEnd(context: Context, at: Long) {
        // On time as long as the process lives; the alarms cover the rest.
        val app = context.applicationContext
        handler.removeCallbacksAndMessages(ending)
        handler.postAtTime(
            { stop(app) },
            ending,
            SystemClock.uptimeMillis() + maxOf(0L, at - System.currentTimeMillis()),
        )
        val manager = alarms(context)
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()
        if (exact) {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, endIntent(context, 0))
        } else {
            // One is at most ten minutes late but waits for a sleeping phone,
            // the other rings on a sleeping phone but may drift further.
            manager.setWindow(AlarmManager.RTC_WAKEUP, at, WINDOW_MS, endIntent(context, 0))
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, endIntent(context, 1))
        }
    }
}

/** Ends a session on time, and picks one up again after a reboot. */
class FocusReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            END -> FocusSession.stop(context)
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> FocusSession.recover(context)
        }
    }

    companion object {
        const val END = "app.ravi.saimo.FOCUS_END"
    }
}
