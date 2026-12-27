package app.ravi.saimo.calls

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import app.ravi.saimo.MainActivity
import app.ravi.saimo.R

/**
 * Keeps the microphone and the connection of a voice call alive while the
 * student uses another app. Runs only during a call (call_room.dart).
 */
class CallService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            } else {
                0
            }
            ServiceCompat.startForeground(this, NOTIFICATION, notification(), type)
        } catch (_: Exception) {
            // Not allowed now: the call goes on while the app is open.
            stopSelf()
        }
        return START_NOT_STICKY
    }

    // Swiped away from the recent apps: Dart is gone, and the call with it.
    override fun onTaskRemoved(rootIntent: Intent?) = stopSelf()

    private fun notification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL, "تماس در جریان", NotificationManager.IMPORTANCE_LOW)
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_notification)
            .setContentTitle("با مشاورت در تماسی")
            .setContentText("برای برگشت به تماس بزن")
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val CHANNEL = "ongoing_call_channel"
        private const val NOTIFICATION = 7303

        fun start(context: Context) =
            ContextCompat.startForegroundService(context, Intent(context, CallService::class.java))

        fun stop(context: Context) {
            context.stopService(Intent(context, CallService::class.java))
        }
    }
}
