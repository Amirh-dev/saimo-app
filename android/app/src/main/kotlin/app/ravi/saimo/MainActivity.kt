package app.ravi.saimo

import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import app.ravi.saimo.calls.CallService
import app.ravi.saimo.focus.AppCatalog
import app.ravi.saimo.focus.FocusSession
import app.ravi.saimo.widgets.HomeWidgets
import app.ravi.saimo.widgets.WidgetStore

class MainActivity : FlutterActivity() {
    // The saimo:// link the app was opened with, until Dart takes it.
    private var pendingLink: String? = null
    private var linksChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A restored activity still carries the link it was first opened
        // with, and that one was already handled.
        if (savedInstanceState == null) pendingLink = linkFrom(intent)
        super.onCreate(savedInstanceState)
        if (isRinging(intent)) showOverLockScreen(true)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // SimoGuard asks this as the app leaves the foreground: a screen that
        // went off means the phone was locked, not that the user left the app.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isScreenOn" -> {
                        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(power.isInteractive)
                    }
                    else -> result.notImplemented()
                }
            }

        // The task alarm page closed: the phone locks again as before.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/alarm")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "release" -> {
                        showOverLockScreen(false)
                        result.success(null)
                    }
                    "access" -> result.success(alarmAccess())
                    "openSetting" -> result.success(openSetting(call.arguments as? String))
                    else -> result.notImplemented()
                }
            }

        // Share sheet for a file the app made (lib/data/share/file_share_io.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/share")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareFile" -> {
                        val path = call.argument<String>("path")
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        val title = call.argument<String>("title") ?: ""
                        if (path == null) {
                            result.success(false)
                        } else {
                            try {
                                val uri = FileProvider.getUriForFile(this, "$packageName.files", java.io.File(path))
                                val send = Intent(Intent.ACTION_SEND).apply {
                                    type = mime
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                startActivity(Intent.createChooser(send, title))
                                result.success(true)
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    // Into the phone's Downloads folder (Android 10+, no permission
                    // needed); false on older phones, which then get the share sheet.
                    "saveDownload" -> {
                        val path = call.argument<String>("path")
                        val name = call.argument<String>("name")
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        if (path == null || name == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                            result.success(false)
                        } else {
                            try {
                                val values = ContentValues().apply {
                                    put(MediaStore.Downloads.DISPLAY_NAME, name)
                                    put(MediaStore.Downloads.MIME_TYPE, mime)
                                    put(MediaStore.Downloads.IS_PENDING, 1)
                                }
                                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                                if (uri == null) {
                                    result.success(false)
                                } else {
                                    contentResolver.openOutputStream(uri)?.use { out ->
                                        java.io.File(path).inputStream().use { it.copyTo(out) }
                                    }
                                    values.clear()
                                    values.put(MediaStore.Downloads.IS_PENDING, 0)
                                    contentResolver.update(uri, values, null, null)
                                    result.success(true)
                                }
                            } catch (e: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // CallRoom (Dart): keeps a voice call on while the app is behind others.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/call")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        CallService.start(applicationContext)
                        result.success(null)
                    }
                    "stop" -> {
                        CallService.stop(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // TimerEndNotice: the timer ran out while the app is open.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/chime")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        playChime()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // FocusMode (Dart): Do Not Disturb and locked apps while studying.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/focus")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "access" -> result.success(focusAccess())
                    "openSetting" -> result.success(openSetting(call.arguments as? String))
                    "start" -> {
                        FocusSession.start(
                            applicationContext,
                            quiet = call.argument<Boolean>("quiet") == true,
                            apps = call.argument<List<String>>("apps").orEmpty().toSet(),
                            until = call.argument<Number>("until")?.toLong() ?: 0L,
                        )
                        result.success(null)
                    }
                    "stop" -> {
                        FocusSession.stop(applicationContext)
                        result.success(null)
                    }
                    "channelCreated" -> {
                        FocusSession.letOwnThrough(applicationContext)
                        result.success(null)
                    }
                    // Reads every app's name and icon: off the main thread.
                    "apps" -> Thread {
                        val apps = try {
                            AppCatalog.list(applicationContext)
                        } catch (e: Exception) {
                            null
                        }
                        runOnUiThread {
                            if (apps == null) result.error("apps", null, null) else result.success(apps)
                        }
                    }.start()
                    else -> result.notImplemented()
                }
            }

        // HomeWidgets (Dart) hands over today's tasks whenever they change;
        // the home-screen widgets draw from that snapshot.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/widgets")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        WidgetStore.save(applicationContext, call.arguments as? String ?: "")
                        HomeWidgets.updateAll(applicationContext)
                        result.success(null)
                    }
                    "clear" -> {
                        WidgetStore.clear(applicationContext)
                        HomeWidgets.updateAll(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // AppLinks takes the pending link on start and again on every
        // "linkAvailable", so a link is handled once even if Dart was not
        // listening yet when it arrived.
        linksChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.ravi.saimo/links")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "takeLink" -> {
                            result.success(pendingLink)
                            pendingLink = null
                        }
                        else -> result.notImplemented()
                    }
                }
            }
    }

    // The app was already open (singleTop): the link arrives here.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (isRinging(intent)) showOverLockScreen(true)
        val link = linkFrom(intent) ?: return
        pendingLink = link
        linksChannel?.invokeMethod("linkAvailable", null)
    }

    // A ringing task alarm or call opened the app (its full-screen intent, a
    // tap or a button): its page shows over the lock screen and turns the
    // screen on. Only then, so the app is never reachable from a locked phone
    // otherwise.
    private fun isRinging(intent: Intent?): Boolean {
        val payload = intent?.getStringExtra("payload") ?: return false
        return when (intent.action) {
            "SELECT_NOTIFICATION" -> payload.contains("\"TASK_ALARM\"") || payload.contains("\"INCOMING_CALL\"")
            // A button of the notification.
            "SELECT_FOREGROUND_NOTIFICATION" -> payload.contains("\"INCOMING_CALL\"")
            else -> false
        }
    }

    private fun showOverLockScreen(show: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(show)
            setTurnScreenOn(show)
        } else {
            ("DEPRECATION")
            val flags = android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (show) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    // What a ringing alarm needs beyond Android's own permissions. Xiaomi
    // deletes the alarms of a swiped-away app and blocks its page unless
    // «نمایش روی صفحه قفل», «نمایش پنجره در پس‌زمینه» and battery «بدون
    // محدودیت» are on. A switch this ROM does not have reads as null.
    private fun alarmAccess(): Map<String, Any?> {
        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
        return mapOf(
            "xiaomi" to isXiaomi(),
            "lockScreen" to if (isXiaomi()) miuiOp(10020) else null,
            "backgroundPopup" to if (isXiaomi()) miuiOp(10021) else null,
            "battery" to power.isIgnoringBatteryOptimizations(packageName),
        )
    }

    // Null for "popup" on phones without that switch.
    private fun focusAccess(): Map<String, Any?> {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        @Suppress("DEPRECATION")
        val usage = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName)
        val notifications = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return mapOf(
            "quiet" to notifications.isNotificationPolicyAccessGranted,
            "usage" to (usage == AppOpsManager.MODE_ALLOWED),
            "overlay" to Settings.canDrawOverlays(this),
            "popup" to if (isXiaomi()) miuiOp(10021) else null,
        )
    }

    // The timer-end tune. Do Not Disturb would mute it, so the session's
    // silence ends first; Android needs a moment to apply that.
    private fun playChime() {
        FocusSession.restoreSound(applicationContext)
        Handler(Looper.getMainLooper()).postDelayed({ ringChime() }, 250)
    }

    // As a notification sound: its volume, and silent when the phone is on
    // silent or vibrate.
    private fun ringChime() {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val player = MediaPlayer.create(this, R.raw.timer_end, attributes, audio.generateAudioSessionId())
            ?: return
        player.setOnCompletionListener { it.release() }
        player.start()
    }

    private fun isXiaomi(): Boolean {
        val names = "${Build.MANUFACTURER} ${Build.BRAND}".lowercase()
        return listOf("xiaomi", "redmi", "poco").any { names.contains(it) }
    }

    // MIUI keeps its own switches as app ops: 10020 show on lock screen,
    // 10021 open pages from the background.
    private fun miuiOp(op: Int): Boolean? = try {
        val ops = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val check = AppOpsManager::class.java.getMethod(
            "checkOpNoThrow",
            Int::class.javaPrimitiveType,
            Int::class.javaPrimitiveType,
            String::class.java,
        )
        check.invoke(ops, op, Process.myUid(), packageName) as Int == AppOpsManager.MODE_ALLOWED
    } catch (e: Exception) {
        null
    }

    // Opens the settings page for one of the alarm's needs, falling back to
    // the app's info page when this phone has no such page.
    private fun openSetting(which: String?): Boolean {
        val pages = mutableListOf<Intent>()
        when (which) {
            "lockScreen", "backgroundPopup" -> if (isXiaomi()) {
                for (page in listOf(
                    "com.miui.permcenter.permissions.PermissionsEditorActivity",
                    "com.miui.permcenter.permissions.AppPermissionsEditorActivity",
                )) {
                    pages += Intent("miui.intent.action.APP_PERM_EDITOR")
                        .setClassName("com.miui.securitycenter", page)
                        .putExtra("extra_pkgname", packageName)
                }
            }
            "battery" -> if (isXiaomi()) {
                pages += Intent()
                    .setClassName("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity")
                    .putExtra("package_name", packageName)
                    .putExtra("package_label", applicationInfo.loadLabel(packageManager).toString())
            }
            "quiet" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    pages += Intent("android.settings.NOTIFICATION_POLICY_ACCESS_DETAIL_SETTINGS", Uri.fromParts("package", packageName, null))
                }
                pages += Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            }
            "usage" -> {
                pages += Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.fromParts("package", packageName, null))
                pages += Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            }
            "overlay" -> pages += Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.fromParts("package", packageName, null))
            "notifications" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                pages += Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
        }
        pages += Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        for (page in pages) {
            try {
                startActivity(page)
                return true
            } catch (e: Exception) {
                // Not on this phone, or not allowed: try the next page.
            }
        }
        return false
    }

    private fun linkFrom(intent: Intent?): String? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        // Reopening from recents replays the original link.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.dataString
    }
}
