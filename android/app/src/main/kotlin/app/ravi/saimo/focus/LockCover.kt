package app.ravi.saimo.focus

import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import app.ravi.saimo.MainActivity
import app.ravi.saimo.R
import app.ravi.saimo.widgets.TextImages

/** The full-screen page over a locked app: back to studying, or home. */
class LockCover(private val context: Context) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var view: View? = null
    private var title: TextView? = null

    val isShown: Boolean get() = view != null

    fun show(app: String) {
        // The mark keeps a Latin app name from turning the line left to right.
        val text = if (app.isEmpty()) "الان وقت درسه، این برنامه قفله" else "\u200Fالان وقت درسه، «$app» قفله"
        if (view != null) {
            title?.text = text
            return
        }
        @Suppress("DEPRECATION")
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            type,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.OPAQUE,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            params.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        // Under the navigation bar too.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) params.fitInsetsTypes = 0
        val page = build(text)
        try {
            windows.addView(page, params)
            view = page
        } catch (_: Exception) {
            // The permission was taken back meanwhile.
            title = null
        }
    }

    fun hide() {
        val page = view ?: return
        view = null
        title = null
        try {
            windows.removeView(page)
        } catch (_: Exception) {
        }
    }

    private fun openSaimo() {
        try {
            context.startActivity(
                Intent(context, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN)
                    .addCategory(Intent.CATEGORY_LAUNCHER)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            )
        } catch (_: Exception) {
        }
        hide()
    }

    private fun dp(value: Int) = (value * context.resources.displayMetrics.density).toInt()

    private fun text(value: String, size: Float, weight: Int, color: Int) = TextView(context).apply {
        text = value
        setTextColor(color)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size)
        typeface = TextImages.face(context, weight)
        gravity = Gravity.CENTER
        textDirection = View.TEXT_DIRECTION_RTL
        setLineSpacing(0f, 1.2f)
    }

    private fun button(value: String, fill: Int, onTap: () -> Unit) = text(value, 15f, 800, Color.WHITE).apply {
        background = GradientDrawable().apply {
            cornerRadius = dp(27).toFloat()
            setColor(fill)
        }
        isClickable = true
        setOnClickListener { onTap() }
    }

    private fun build(heading: String): View {
        val column = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(28), 0, dp(28), 0)
        }
        fun add(child: View, width: Int, height: Int, top: Int) =
            column.addView(child, LinearLayout.LayoutParams(width, height).apply { topMargin = top })
        val wrap = LinearLayout.LayoutParams.WRAP_CONTENT
        val fill = LinearLayout.LayoutParams.MATCH_PARENT

        add(ImageView(context).apply { setImageResource(R.mipmap.launcher_icon) }, dp(76), dp(76), 0)
        add(text(heading, 21f, 900, Color.WHITE).also { title = it }, fill, wrap, dp(22))
        add(text("درست که تموم شد، خودش باز می‌شه.", 14f, 500, Color.parseColor("#A9ACC9")), fill, wrap, dp(8))
        add(button("برمی‌گردم سر درسم", Color.parseColor("#F14922")) { openSaimo() }, fill, dp(54), dp(34))
        add(button("بستن", Color.parseColor("#2A2D47")) { hide() }, fill, dp(54), dp(10))

        // The back key closes the cover; the locked app is already gone.
        return object : FrameLayout(context) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode != KeyEvent.KEYCODE_BACK) return super.dispatchKeyEvent(event)
                if (event.action == KeyEvent.ACTION_UP) hide()
                return true
            }
        }.apply {
            setBackgroundColor(Color.parseColor("#12142A"))
            isClickable = true
            isFocusableInTouchMode = true
            addView(
                column,
                FrameLayout.LayoutParams(fill, wrap, Gravity.CENTER),
            )
        }
    }
}
