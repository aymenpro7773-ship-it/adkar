package com.example.muslim_adhkar

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

class DhikrOverlayService : Service() {

    companion object {
        const val ACTION_SHOW = "com.example.muslim_adhkar.SHOW_OVERLAY"
        const val ACTION_HIDE = "com.example.muslim_adhkar.HIDE_OVERLAY"
        private const val CHANNEL_ID = "azkari_overlay_service_channel"
        private const val NOTIF_ID = 7070

        @Volatile
        private var activeInstance: DhikrOverlayService? = null

        fun hideActiveOverlay() {
            val inst = activeInstance ?: return
            inst.mainHandler.post {
                inst.removeOverlay()
                try {
                    ServiceCompat.stopForeground(inst, ServiceCompat.STOP_FOREGROUND_REMOVE)
                } catch (_: Exception) {
                }
                inst.stopSelf()
            }
        }
    }

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int
    ): Int {
        if (intent?.action == ACTION_HIDE) {
            removeOverlay()
            try {
                ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            } catch (_: Exception) {
            }
            stopSelf()
            return START_NOT_STICKY
        }

        ensureForegroundIfNeeded()

        when (intent?.action) {
            ACTION_SHOW -> {
                if (hasOverlayPermission()) {
                    showOverlay(intent)
                }
            }
        }

        return START_NOT_STICKY
    }

    private fun ensureForegroundIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "تنبيهات أذكاري العائمة",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "خدمة عرض التنبيه فوق التطبيقات"
                    setSound(null, null)
                    enableVibration(false)
                }
                nm.createNotificationChannel(channel)

                val notification: Notification = NotificationCompat.Builder(this, CHANNEL_ID)
                    .setContentTitle("أذكاري")
                    .setContentText("تنبيه فوق التطبيقات")
                    .setSmallIcon(R.mipmap.ic_launcher)
                    .setOngoing(true)
                    .build()

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    startForeground(
                        NOTIF_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                    )
                } else {
                    startForeground(NOTIF_ID, notification)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun hasOverlayPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            Settings.canDrawOverlays(this)
    }

    private fun dp(value: Int): Int {
        return (value * resources.displayMetrics.density).toInt()
    }

    private fun iconGlyphFor(name: String): String {
        return when (name) {
            "نجمة" -> "✦"
            "مسبحة" -> "📿"
            "جرس" -> "🔔"
            "مسجد" -> "🕌"
            "هلال" -> "☾"
            else -> "☾"
        }
    }

    private fun showOverlay(intent: Intent) {
        removeOverlay()

        val isAdhan = intent.getBooleanExtra("isAdhan", false)
        val title = intent.getStringExtra("title") ?: "ذكر الله"
        val body = intent.getStringExtra("body") ?: ""
        val shapeIndex = intent.getIntExtra("shapeIndex", 0)
        val placement = intent.getStringExtra("placement") ?: "وسط الشاشة"
        val iconShapeName = intent.getStringExtra("iconShapeName") ?: if (isAdhan) "مسجد" else "هلال"
        val showOrnaments = intent.getBooleanExtra("showOrnaments", true)
        val scale = intent.getDoubleExtra("scale", 1.0).coerceIn(0.75, 1.35).toFloat()

        val primaryColor = intent.getIntExtra(
            "primaryColor", if (isAdhan) 0xFF047857.toInt() else 0xFF0F766E.toInt()
        )
        val surfaceColor = intent.getIntExtra(
            "surfaceColor", Color.WHITE
        )
        val borderColor = intent.getIntExtra(
            "borderColor", if (isAdhan) 0xFFD97706.toInt() else 0xFF2DD4BF.toInt()
        )
        val textColor = intent.getIntExtra(
            "textColor", 0xFF102A27.toInt()
        )

        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        windowManager = wm

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val verticalGravity = when (placement) {
            "أعلى الشاشة" -> Gravity.TOP
            "أسفل الشاشة" -> Gravity.BOTTOM
            else -> Gravity.CENTER_VERTICAL
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = verticalGravity or Gravity.CENTER_HORIZONTAL
            y = if (verticalGravity == Gravity.CENTER_VERTICAL) 0 else dp(40)
        }

        val radiusDp = when (shapeIndex) {
            0 -> 28
            1 -> 22
            2 -> 16
            else -> 20
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding(dp(18), dp(16), dp(18), dp(14))

            background = GradientDrawable().apply {
                setColor(surfaceColor)
                cornerRadius = dp(radiusDp).toFloat()
                setStroke(dp(2), borderColor)
            }

            elevation = dp(12).toFloat()
        }

        val headerText = buildString {
            append(iconGlyphFor(iconShapeName))
            append("  ")
            append(title)
            if (showOrnaments) {
                append("  ✦")
            }
        }

        val titleView = TextView(this).apply {
            text = headerText
            textSize = 17f * scale
            setTextColor(primaryColor)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(8))
        }

        val bodyView = TextView(this).apply {
            text = body
            textSize = 15f * scale
            setTextColor(textColor)
            gravity = Gravity.CENTER
            setLineSpacing(dp(4).toFloat(), 1f)
            setPadding(dp(4), dp(4), dp(4), dp(12))
        }

        val buttons = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
        }

        if (isAdhan) {
            val stopAdhanButton = Button(this).apply {
                text = "إيقاف الأذان"
                textSize = 13.5f
                setTextColor(Color.WHITE)
                typeface = Typeface.DEFAULT_BOLD
                background = GradientDrawable().apply {
                    setColor(0xFFDC2626.toInt())
                    cornerRadius = dp(14).toFloat()
                }
                setOnClickListener {
                    if (!AdhanPlaybackService.stopActiveInstance()) {
                        try {
                            stopService(Intent(this@DhikrOverlayService, AdhanPlaybackService::class.java))
                        } catch (_: Exception) {
                        }
                    }
                    removeOverlay()
                    try {
                        ServiceCompat.stopForeground(this@DhikrOverlayService, ServiceCompat.STOP_FOREGROUND_REMOVE)
                    } catch (_: Exception) {
                    }
                    stopSelf()
                }
            }
            buttons.addView(
                stopAdhanButton,
                LinearLayout.LayoutParams(0, dp(44), 1.4f).apply {
                    marginEnd = dp(8)
                }
            )
        } else {
            val closeButton = Button(this).apply {
                text = "إغلاق"
                textSize = 13f * scale
                setOnClickListener {
                    removeOverlay()
                    ServiceCompat.stopForeground(this@DhikrOverlayService, ServiceCompat.STOP_FOREGROUND_REMOVE)
                    stopSelf()
                }
            }
            buttons.addView(
                closeButton,
                LinearLayout.LayoutParams(0, dp(44), 1f).apply {
                    marginEnd = dp(8)
                }
            )
        }

        val openButton = Button(this).apply {
            text = "فتح التطبيق"
            textSize = 13f * scale
            setTextColor(primaryColor)
            background = GradientDrawable().apply {
                setColor(0x14000000)
                cornerRadius = dp(14).toFloat()
                setStroke(1, primaryColor)
            }
            setOnClickListener {
                removeOverlay()
                packageManager.getLaunchIntentForPackage(packageName)?.let {
                    it.addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                    )
                    startActivity(it)
                }
                ServiceCompat.stopForeground(this@DhikrOverlayService, ServiceCompat.STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
        }

        buttons.addView(
            openButton,
            LinearLayout.LayoutParams(0, dp(44), 1f)
        )

        card.addView(titleView)
        card.addView(bodyView)
        card.addView(buttons)

        val wrapper = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), 0, dp(16), 0)
            addView(card)
        }

        try {
            overlayView = wrapper
            wm.addView(wrapper, params)
        } catch (_: Exception) {
            overlayView = null
        }
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        try {
            windowManager?.removeView(view)
        } catch (_: Exception) {
        } finally {
            overlayView = null
        }
    }

    override fun onDestroy() {
        removeOverlay()
        if (activeInstance === this) activeInstance = null
        super.onDestroy()
    }
}
