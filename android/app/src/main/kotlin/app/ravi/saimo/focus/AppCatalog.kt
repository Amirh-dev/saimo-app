package app.ravi.saimo.focus

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.provider.AlarmClock
import android.provider.Settings
import android.provider.Telephony
import android.telecom.TelecomManager
import java.io.ByteArrayOutputStream

/** The phone's apps, for choosing which ones to lock. */
object AppCatalog {
    private const val ICON = 96

    /** Messengers and feeds students lose time in, preselected in the list. */
    private val distracting = setOf(
        "com.instagram.android", "org.telegram.messenger", "org.telegram.messenger.web", "org.telegram.plus",
        "org.thunderdog.challegram", "com.whatsapp", "com.google.android.youtube", "com.twitter.android",
        "com.zhiliaoapp.musically", "com.snapchat.android", "com.discord", "com.pinterest",
        "com.instagram.barcelona", "com.facebook.katana", "com.reddit.frontpage", "ir.eitaa.messenger",
        "ir.nasim", "app.rbmain.a", "ir.resaneh1.iptv", "mobi.mmdt.ottplus", "com.aparat",
    )

    fun homes(context: Context): Set<String> = packages(
        context,
        Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
    )

    fun label(context: Context, app: String): String = try {
        val packages = context.packageManager
        packages.getApplicationLabel(packages.getApplicationInfo(app, 0)).toString()
    } catch (_: Exception) {
        ""
    }

    /** Every app with an icon, minus the ones a phone must keep open. */
    fun list(context: Context): List<Map<String, Any>> {
        val packages = context.packageManager
        val keep = kept(context)
        return packages.queryIntentActivities(launcher(), 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .filter { it.packageName !in keep }
            .map {
                mapOf(
                    "id" to it.packageName,
                    "name" to packages.getApplicationLabel(it).toString(),
                    "distracting" to isDistracting(it),
                    "icon" to icon(packages, it),
                )
            }
    }

    private fun launcher() = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)

    // Calls, messages, settings and the clock always open.
    private fun kept(context: Context): Set<String> {
        val keep = homes(context).toMutableSet()
        keep += context.packageName
        // Pixel's emergency app.
        keep += "com.google.android.apps.safetyhub"
        keep += packages(context, Intent(Settings.ACTION_SETTINGS))
        keep += packages(context, Intent(Intent.ACTION_DIAL))
        keep += packages(context, Intent(AlarmClock.ACTION_SHOW_ALARMS))
        (context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager)?.defaultDialerPackage?.let { keep += it }
        Telephony.Sms.getDefaultSmsPackage(context)?.let { keep += it }
        return keep
    }

    private fun packages(context: Context, intent: Intent): Set<String> =
        context.packageManager.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY)
            .map { it.activityInfo.packageName }
            .toSet()

    private fun isDistracting(app: ApplicationInfo): Boolean {
        if (app.packageName in distracting) return true
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return app.category == ApplicationInfo.CATEGORY_GAME || app.category == ApplicationInfo.CATEGORY_SOCIAL
    }

    private fun icon(packages: PackageManager, app: ApplicationInfo): ByteArray = try {
        val bitmap = Bitmap.createBitmap(ICON, ICON, Bitmap.Config.ARGB_8888)
        packages.getApplicationIcon(app).apply {
            setBounds(0, 0, ICON, ICON)
            draw(Canvas(bitmap))
        }
        ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    } catch (_: Exception) {
        ByteArray(0)
    }
}
