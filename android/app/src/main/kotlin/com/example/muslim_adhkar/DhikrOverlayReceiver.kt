package com.example.muslim_adhkar

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.text.Spannable
import android.text.SpannableString
import android.text.style.ForegroundColorSpan
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

class DhikrOverlayReceiver : BroadcastReceiver() {

    companion object {
        private var overlayView: View? = null
        private var windowManager: WindowManager? = null
        private val mainHandler = Handler(Looper.getMainLooper())
        private var autoDismissRunnable: Runnable? = null
        private var highlightRunnable: Runnable? = null
        private var audioPollRunnable: Runnable? = null

        private val DEFAULT_PERIODIC_POOL = listOf(
            "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ.",
            "أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ.",
            "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ الْعَلِيِّ الْعَظِيمِ.",
            "اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ.",
            "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.",
            "سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ."
        )

        fun hideOverlay() {
            autoDismissRunnable?.let { mainHandler.removeCallbacks(it) }
            autoDismissRunnable = null
            highlightRunnable?.let { mainHandler.removeCallbacks(it) }
            highlightRunnable = null
            audioPollRunnable?.let { mainHandler.removeCallbacks(it) }
            audioPollRunnable = null
            try {
                overlayView?.let { view ->
                    windowManager?.removeView(view)
                }
            } catch (_: Exception) {
            } finally {
                overlayView = null
            }
        }
    }

    private class CircularRingView(
        context: Context,
        private val fillColor: Int,
        private val trackColor: Int,
        private val ringColor: Int,
        private val ringStrokePx: Float
    ) : View(context) {
        var progressFraction: Float = 0f
            set(value) {
                field = value.coerceIn(0f, 1f)
                invalidate()
            }

        private val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = fillColor
        }
        private val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = trackColor
            strokeWidth = ringStrokePx
        }
        private val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            color = ringColor
            strokeWidth = ringStrokePx
            strokeCap = Paint.Cap.ROUND
        }
        private val oval = RectF()

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            val cx = width / 2f
            val cy = height / 2f
            val radius = (minOf(width, height) / 2f) - ringStrokePx
            if (radius <= 0f) return
            canvas.drawCircle(cx, cy, radius, bgPaint)
            oval.set(cx - radius, cy - radius, cx + radius, cy + radius)
            canvas.drawOval(oval, trackPaint)
            if (progressFraction > 0f) {
                canvas.drawArc(oval, -90f, progressFraction * 360f, false, arcPaint)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val scheduledId = intent.getIntExtra("id", -1)
        val isPeriodic = intent.getBooleanExtra("isPeriodic", false)
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        if (isPeriodic) {
            val periodicEnabled = prefs.getBoolean("flutter.azkari_notifications_enabled_v1", true)
            if (!periodicEnabled) {
                return
            }
        }

        if (scheduledId >= 0) {
            DhikrOverlayScheduler.reschedule(context, scheduledId)
        }

        if (isPeriodic && scheduledId >= 0) {
            val nowMs = System.currentTimeMillis()
            val lastMs = try {
                prefs.getLong("flutter.azkari_last_periodic_ms_v1", 0L)
            } catch (_: ClassCastException) {
                prefs.getInt("flutter.azkari_last_periodic_ms_v1", 0).toLong()
            }
            if (lastMs > 0L && (nowMs - lastMs) in 0L..44_999L) {
                return
            }
            prefs.edit().putLong("flutter.azkari_last_periodic_ms_v1", nowMs).apply()
        }

        DhikrOverlayService.hideActiveOverlay()

        val isWird = intent.getBooleanExtra("isWird", false)
        val rawTitle = (intent.getStringExtra("title") ?: "ذكر الله").trim()

        var body: String
        var wirdRemaining = intent.getIntExtra("remainingCount", 100)
        var wirdTarget = intent.getIntExtra("targetCount", 100)

        if (isWird) {
            val snapshot = readWirdSnapshot(prefs)
            body = snapshot.first
            wirdRemaining = snapshot.second
            wirdTarget = snapshot.third
        } else if (isPeriodic || intent.getStringExtra("body") == "__PERIODIC__") {
            body = nextPeriodicDhikrText(prefs)
        } else {
            val rawBody = (intent.getStringExtra("body") ?: "").trim()
            body = if (rawBody.isNotEmpty()) rawBody else rawTitle
        }

        if (body.isEmpty()) return

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !Settings.canDrawOverlays(context)
        ) {
            showFallbackNotification(
                context,
                rawTitle,
                if (isWird) "$body (المتبقي: $wirdRemaining من $wirdTarget)" else body,
                if (scheduledId >= 0) scheduledId else 8160,
                intent.getStringExtra("sectionKey") ?: ""
            )
            return
        }

        val extras = intent.extras
        val rawScale = when {
            extras == null -> 0.72f
            extras.containsKey("sizeScale") -> when (val v = extras.get("sizeScale")) {
                is Float -> v
                is Double -> v.toFloat()
                is Int -> v.toFloat()
                else -> 0.72f
            }
            extras.containsKey("scale") -> when (val v = extras.get("scale")) {
                is Double -> v.toFloat()
                is Float -> v
                is Int -> v.toFloat()
                else -> 0.72f
            }
            else -> 0.72f
        }

        val normalizedScale = if (rawScale > 3.0f) rawScale / 100f else rawScale
        val sizeScale = normalizedScale.coerceIn(0.55f, 1.35f)

        val shapeIndex = intent.getIntExtra("shapeIndex", 0)
        val placement = intent.getStringExtra("placement") ?: "أعلى الشاشة"
        val sideAlignment = intent.getStringExtra("sideAlignment") ?: "وسط"
        val colorName = intent.getStringExtra("colorName") ?: "فيروزي"
        val iconShapeName = intent.getStringExtra("iconShapeName") ?: "هلال"
        val fontFamily = intent.getStringExtra("fontFamily") ?: "Amiri"
        val decorated = intent.getBooleanExtra("decoration", intent.getBooleanExtra("showOrnaments", true))
        val progressiveHighlight = intent.getBooleanExtra(
            "progressiveHighlight",
            prefs.getBoolean("flutter.progressiveHighlightEnabled", true)
        )
        val durationSeconds = intent.getIntExtra("durationSeconds", 12).coerceIn(4, 300)
        val snoozeMinutes = intent.getIntExtra("snoozeMinutes", 30).coerceIn(15, 180)

        val extraBorder = intent.getIntExtra("borderColor", 0)
        val accentColor = if (extraBorder != 0) extraBorder else resolveColor(colorName)

        val templateColor = intent.getIntExtra(
            "templateColor",
            intent.getIntExtra("surfaceColor", Color.WHITE)
        )
        val textColor = intent.getIntExtra("textColor", 0xFF0A192F.toInt())
        val iconColor = intent.getIntExtra("iconColor", accentColor)
        val overlayType = intent.getStringExtra("overlayType") ?: "compact"
        val sectionKey = intent.getStringExtra("sectionKey") ?: ""
        val audioAsset = intent.getStringExtra("audioAsset") ?: ""

        playConfiguredFeedback(prefs, context)

        if (overlayType == "circle") {
            showCircleAudioOverlay(
                context = context,
                title = rawTitle,
                body = body,
                sizeScale = sizeScale,
                placement = placement,
                sideAlignment = sideAlignment,
                surface = templateColor,
                border = accentColor,
                text = textColor,
                iconColor = iconColor,
                fontFamily = fontFamily,
                sectionKey = sectionKey,
                audioAsset = audioAsset
            )
        } else {
            showShapedOverlay(
                context = context,
                title = rawTitle,
                body = body,
                sizeScale = sizeScale,
                shapeIndex = shapeIndex,
                placement = placement,
                sideAlignment = sideAlignment,
                iconShapeName = iconShapeName,
                fontFamily = fontFamily,
                decorated = decorated,
                progressiveHighlight = progressiveHighlight,
                durationSeconds = durationSeconds,
                surface = templateColor,
                border = accentColor,
                text = textColor,
                iconColor = iconColor,
                sectionKey = sectionKey,
                isWird = isWird,
                wirdRemaining = wirdRemaining,
                wirdTarget = wirdTarget,
                snoozeMinutes = snoozeMinutes
            )
        }
    }

    private fun readWirdSnapshot(prefs: SharedPreferences): Triple<String, Int, Int> {
        return try {
            val raw = prefs.getString("flutter.wird_countdown_state_v2", null)
            if (raw != null) {
                val state = JSONObject(raw)
                val target = state.optInt("targetCount", 100).coerceAtLeast(1)
                val remaining = state.optInt("remainingCount", target).coerceIn(0, target)
                val txt = state.optString("text", "سبحان الله وبحمده")
                Triple(txt, remaining, target)
            } else {
                Triple("سبحان الله وبحمده", 100, 100)
            }
        } catch (_: Exception) {
            Triple("سبحان الله وبحمده", 100, 100)
        }
    }

    private fun nextPeriodicDhikrText(prefs: SharedPreferences): String {
        return try {
            val raw = prefs.getString("flutter.azkari_periodic_pool_v1", null)
            val list = if (!raw.isNullOrBlank()) {
                val arr = JSONArray(raw)
                (0 until arr.length()).mapNotNull { arr.optString(it).takeIf { s -> s.isNotBlank() } }
            } else {
                emptyList()
            }
            val pool = if (list.isNotEmpty()) list else DEFAULT_PERIODIC_POOL
            val currentIdx = prefs.getInt("flutter.azkari_periodic_index_native_v1", 0)
            val chosen = pool[currentIdx % pool.size]
            prefs.edit().putInt("flutter.azkari_periodic_index_native_v1", (currentIdx + 1) % pool.size).apply()
            chosen
        } catch (_: Exception) {
            DEFAULT_PERIODIC_POOL.first()
        }
    }

    private fun resolveColor(colorName: String): Int {
        return when (colorName) {
            "زمردي" -> 0xFF10B981.toInt()
            "كحلي" -> 0xFF3B82F6.toInt()
            "ذهبي" -> 0xFFD97706.toInt()
            "فيروزي" -> 0xFF14B8A6.toInt()
            else -> 0xFF14B8A6.toInt()
        }
    }

    private fun resolveTypeface(fontFamily: String, bold: Boolean): Typeface {
        val style = if (bold) Typeface.BOLD else Typeface.NORMAL
        return when (fontFamily) {
            "Amiri" -> Typeface.create(Typeface.SERIF, style)
            "Cairo" -> Typeface.create("sans-serif-medium", style)
            "Tajawal" -> Typeface.create("sans-serif-light", style)
            "Almarai" -> Typeface.create("sans-serif", style)
            else -> Typeface.create(Typeface.SANS_SERIF, style)
        }
    }

    private fun resolveIconGlyph(name: String): String {
        return when (name) {
            "نجمة" -> "✦"
            "مسبحة" -> "📿"
            "جرس" -> "🔔"
            "مسجد" -> "🕌"
            "قلب" -> "🤍"
            "هلال" -> "☾"
            else -> "☾"
        }
    }

    private fun resolveCombinedGravity(
        placement: String,
        sideAlignment: String,
        forceTop: Boolean,
        density: Float
    ): Triple<Int, Int, Int> {
        val vertical = if (forceTop) {
            Gravity.TOP
        } else {
            when (placement) {
                "وسط الشاشة" -> Gravity.CENTER_VERTICAL
                "أسفل الشاشة" -> Gravity.BOTTOM
                else -> Gravity.TOP
            }
        }
        val horizontal = when (sideAlignment) {
            "يمين" -> Gravity.RIGHT
            "يسار" -> Gravity.LEFT
            else -> Gravity.CENTER_HORIZONTAL
        }
        val yOffset = if (forceTop) {
            0
        } else when (vertical) {
            Gravity.BOTTOM -> (54 * density).toInt()
            Gravity.TOP -> (36 * density).toInt()
            else -> 0
        }
        val xOffset = if (horizontal == Gravity.CENTER_HORIZONTAL) 0 else (12 * density).toInt()
        return Triple(vertical or horizontal, xOffset, yOffset)
    }

    private fun resolveShapeBackground(
        shapeIndex: Int,
        surface: Int,
        border: Int,
        decorated: Boolean,
        density: Float
    ): GradientDrawable {
        val strokePx = ((if (decorated) 2.2f else 1.3f) * density).toInt().coerceAtLeast(1)
        return GradientDrawable().apply {
            setColor(surface)
            val finalStroke = if (shapeIndex == 2) strokePx + (1.2f * density).toInt() else strokePx
            setStroke(finalStroke, border)
            when (shapeIndex) {
                0 -> cornerRadius = 999f * density // دائري عائم أنيق
                1 -> cornerRadius = 22f * density  // أسطواني مدمج
                2 -> cornerRadius = 10f * density  // مربع مزخرف بإطار
                3 -> cornerRadii = floatArrayOf(
                    4f * density, 4f * density,
                    4f * density, 4f * density,
                    24f * density, 24f * density,
                    24f * density, 24f * density
                ) // منسدل من الأعلى
                else -> cornerRadius = 18f * density // نازل بخيط
            }
        }
    }

    private fun startProgressiveHighlight(
        bodyView: TextView,
        fullText: String,
        originalTextColor: Int,
        enabled: Boolean
    ) {
        highlightRunnable?.let { mainHandler.removeCallbacks(it) }
        highlightRunnable = null
        bodyView.setTextColor(originalTextColor)
        bodyView.text = fullText
        if (!enabled || fullText.isEmpty()) return

        val length = fullText.length
        val stepMs = (5400L / length.coerceAtLeast(1)).coerceIn(45L, 115L)
        var currentIndex = 1
        var finishingPass = false
        val runnable = object : Runnable {
            override fun run() {
                if (overlayView == null) return
                if (finishingPass) {
                    bodyView.text = fullText
                    bodyView.setTextColor(originalTextColor)
                    highlightRunnable = null
                    return
                }
                val span = SpannableString(fullText)
                val end = currentIndex.coerceIn(0, length)
                if (end > 0) {
                    span.setSpan(
                        ForegroundColorSpan(0xFFEF4444.toInt()),
                        0,
                        end,
                        Spannable.SPAN_EXCLUSIVE_EXCLUSIVE
                    )
                }
                bodyView.text = span
                if (currentIndex < length) {
                    currentIndex++
                    mainHandler.postDelayed(this, stepMs)
                } else {
                    finishingPass = true
                    mainHandler.postDelayed(this, 650L)
                }
            }
        }
        highlightRunnable = runnable
        mainHandler.postDelayed(runnable, 260L)
    }

    private fun formatMs(ms: Int): String {
        val totalSec = ms.coerceAtLeast(0) / 1000
        return String.format("%02d:%02d", totalSec / 60, totalSec % 60)
    }

    private fun showCircleAudioOverlay(
        context: Context,
        title: String,
        body: String,
        sizeScale: Float,
        placement: String,
        sideAlignment: String,
        surface: Int,
        border: Int,
        text: Int,
        iconColor: Int,
        fontFamily: String,
        sectionKey: String,
        audioAsset: String
    ) {
        hideOverlay()
        val appContext = context.applicationContext
        val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = wm
        val density = appContext.resources.displayMetrics.density
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        // مشغل دائري جانبي أنيق صغير بحجم 86dp + زر الإغلاق تحته
        val horizGravity = if (sideAlignment == "يسار") Gravity.LEFT else Gravity.RIGHT
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            this.gravity = Gravity.CENTER_VERTICAL or horizGravity
            x = (12 * density).toInt()
            y = 0
        }

        val neonAccent = when (sectionKey.lowercase()) {
            "evening", "المساء" -> 0xFF38BDF8.toInt()
            "friday", "الجمعة" -> 0xFF10B981.toInt()
            else -> 0xFF00F5D4.toInt()
        }
        val neonTrack = (neonAccent and 0x00FFFFFF) or 0x33000000
        val orbBg = 0xEE0B1220.toInt()

        val rootContainer = LinearLayout(appContext).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            clipChildren = false
            clipToPadding = false
            setPadding((6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt(), (6 * density).toInt())
        }

        val orbSizePx = (86 * density).toInt()
        val orbFrame = FrameLayout(appContext)
        val ringView = CircularRingView(
            appContext,
            fillColor = orbBg,
            trackColor = neonTrack,
            ringColor = neonAccent,
            ringStrokePx = 5f * density
        )
        orbFrame.addView(
            ringView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            orbFrame.outlineSpotShadowColor = neonAccent
            orbFrame.outlineAmbientShadowColor = neonAccent
            orbFrame.elevation = 10f * density
        }

        val centerBtnSize = (54 * density).toInt()
        var started = false
        val playCircle = TextView(appContext).apply {
            this.text = if (audioAsset.isNotEmpty()) "▶" else "📖"
            textSize = 22f
            setTextColor(0xFF07111E.toInt())
            gravity = Gravity.CENTER
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(neonAccent)
                setStroke((1.5f * density).toInt().coerceAtLeast(1), Color.WHITE)
            }
            setOnClickListener {
                if (audioAsset.isEmpty()) {
                    if (sectionKey.isNotEmpty()) openSection(appContext, sectionKey)
                    hideOverlay()
                    return@setOnClickListener
                }
                val audioIntent = Intent(appContext, DhikrMediaPlaybackService::class.java)
                if (!started || DhikrMediaPlaybackService.readProgress() == null) {
                    audioIntent.action = DhikrMediaPlaybackService.ACTION_PLAY
                    audioIntent.putExtra("assetPath", audioAsset)
                    audioIntent.putExtra("title", title)
                    started = true
                } else {
                    audioIntent.action = DhikrMediaPlaybackService.ACTION_TOGGLE
                }
                try {
                    ContextCompat.startForegroundService(appContext, audioIntent)
                } catch (_: Exception) {
                }
            }
        }
        orbFrame.addView(
            playCircle,
            FrameLayout.LayoutParams(centerBtnSize, centerBtnSize).apply {
                this.gravity = Gravity.CENTER
            }
        )

        rootContainer.addView(orbFrame, LinearLayout.LayoutParams(orbSizePx, orbSizePx))

        val labelChip = TextView(appContext).apply {
            this.text = title.ifBlank { "أذكار" }
            textSize = 10.5f
            setTextColor(neonAccent)
            gravity = Gravity.CENTER
            typeface = resolveTypeface(fontFamily, true)
            setPadding((10 * density).toInt(), (3 * density).toInt(), (10 * density).toInt(), (3 * density).toInt())
            background = GradientDrawable().apply {
                setColor(orbBg)
                cornerRadius = 99f * density
                setStroke((1.2f * density).toInt().coerceAtLeast(1), neonAccent)
            }
            setOnClickListener {
                if (sectionKey.isNotEmpty()) openSection(appContext, sectionKey)
                hideOverlay()
            }
        }
        rootContainer.addView(
            labelChip,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = (6 * density).toInt()
            }
        )

        val closeBtnSize = (28 * density).toInt()
        val closeBtn = TextView(appContext).apply {
            this.text = "✕"
            textSize = 13f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(0xE60B1220.toInt())
                setStroke((1.3f * density).toInt().coerceAtLeast(1), neonAccent)
            }
            setOnClickListener {
                hideOverlay()
            }
        }
        rootContainer.addView(
            closeBtn,
            LinearLayout.LayoutParams(closeBtnSize, closeBtnSize).apply {
                topMargin = (6 * density).toInt()
            }
        )

        if (audioAsset.isNotEmpty()) {
            val pollTask = object : Runnable {
                override fun run() {
                    if (overlayView == null) return
                    val snap = DhikrMediaPlaybackService.readProgress()
                    if (snap != null) {
                        val pos = snap["positionMs"] ?: 0
                        val dur = snap["durationMs"] ?: 0
                        val playing = (snap["isPlaying"] ?: 0) == 1
                        ringView.progressFraction = if (dur > 0) pos.toFloat() / dur.toFloat() else 0f
                        playCircle.text = if (playing) "⏸" else "▶"
                    } else {
                        ringView.progressFraction = 0f
                        playCircle.text = "▶"
                    }
                    mainHandler.postDelayed(this, 600L)
                }
            }
            audioPollRunnable = pollTask
            mainHandler.post(pollTask)
        }

        try {
            overlayView = rootContainer
            wm.addView(rootContainer, params)
        } catch (error: Exception) {
            Log.e("DhikrOverlayReceiver", "Circle overlay failed", error)
            hideOverlay()
            showFallbackNotification(appContext, title, body, 8161, sectionKey)
        }
    }

    private fun showShapedOverlay(
        context: Context,
        title: String,
        body: String,
        sizeScale: Float,
        shapeIndex: Int,
        placement: String,
        sideAlignment: String,
        iconShapeName: String,
        fontFamily: String,
        decorated: Boolean,
        progressiveHighlight: Boolean,
        durationSeconds: Int,
        surface: Int,
        border: Int,
        text: Int,
        iconColor: Int,
        sectionKey: String,
        isWird: Boolean,
        wirdRemaining: Int,
        wirdTarget: Int,
        snoozeMinutes: Int
    ) {
        hideOverlay()

        val appContext = context.applicationContext
        val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = wm

        val density = appContext.resources.displayMetrics.density
        val screenWidthPx = appContext.resources.displayMetrics.widthPixels

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val isHangingThread = shapeIndex == 4
        val (targetGravity, xOff, yOff) = resolveCombinedGravity(
            placement,
            sideAlignment,
            forceTop = false,
            density = density
        )

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = targetGravity
            x = xOff
            y = yOff
        }

        val lengthFactor = when {
            body.length <= 28 -> 1.08f
            body.length <= 75 -> 0.98f
            body.length <= 145 -> 0.88f
            else -> 0.78f
        }
        val dynamicTextSize = (15.5f * sizeScale * lengthFactor).coerceIn(11.5f, 22f)
        val padH = ((14f + (body.length.coerceAtMost(100) / 100f) * 6f) * sizeScale * density).toInt()
        val padV = (10f * sizeScale * density).toInt()
        val maxCardWidth = (screenWidthPx * 0.88f).toInt()

        val card = LinearLayout(appContext).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER
            setPadding(padH, padV, padH, padV)
            background = resolveShapeBackground(shapeIndex, surface, border, decorated, density)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val shadowAlpha = if (decorated) 0x66000000.toInt() else 0x33000000.toInt()
                val shadowColor = (border and 0x00FFFFFF) or shadowAlpha
                outlineSpotShadowColor = shadowColor
                outlineAmbientShadowColor = shadowColor
            }
            elevation = (if (decorated) 9f else 4f) * density
        }

        if (shapeIndex == 3) {
            val handle = View(appContext).apply {
                background = GradientDrawable().apply {
                    setColor((border and 0x00FFFFFF) or 0x66000000)
                    cornerRadius = 99f
                }
            }
            card.addView(
                handle,
                LinearLayout.LayoutParams((36 * density).toInt(), (4 * density).toInt()).apply {
                    bottomMargin = (6 * density).toInt()
                }
            )
        }

        val contentRow = LinearLayout(appContext).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER_VERTICAL
        }

        val badgeSize = (34f * sizeScale * density).toInt().coerceAtLeast((26 * density).toInt())
        val iconBadge = TextView(appContext).apply {
            this.text = resolveIconGlyph(iconShapeName)
            textSize = (15f * sizeScale).coerceIn(12f, 20f)
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                shape = if (shapeIndex == 2) GradientDrawable.RECTANGLE else GradientDrawable.OVAL
                if (shapeIndex == 2) cornerRadius = 8f * density
                setColor(iconColor)
            }
        }
        contentRow.addView(
            iconBadge,
            LinearLayout.LayoutParams(badgeSize, badgeSize).apply {
                marginEnd = (10 * density).toInt()
            }
        )

        val bodyView = TextView(appContext).apply {
            this.text = body
            textSize = dynamicTextSize
            setTextColor(text)
            typeface = resolveTypeface(fontFamily, decorated)
            gravity = Gravity.CENTER_VERTICAL or Gravity.START
            maxWidth = (maxCardWidth - badgeSize - (40 * density).toInt()).coerceAtLeast((150 * density).toInt())
            setLineSpacing(3f * density, 1.15f)
        }
        contentRow.addView(bodyView)

        var countdownRing: CircularRingView? = null
        var countdownLabel: TextView? = null

        if (isWird) {
            val countBoxSize = (46f * sizeScale.coerceIn(0.8f, 1.2f) * density).toInt()
            val frame = FrameLayout(appContext)
            val ring = CircularRingView(
                appContext,
                fillColor = (border and 0x00FFFFFF) or 0x1A000000,
                trackColor = (border and 0x00FFFFFF) or 0x33000000,
                ringColor = border,
                ringStrokePx = 3f * density
            ).apply {
                progressFraction = wirdRemaining.toFloat() / wirdTarget.coerceAtLeast(1).toFloat()
            }
            val numView = TextView(appContext).apply {
                this.text = "$wirdRemaining"
                textSize = (13.5f * sizeScale.coerceIn(0.85f, 1.15f))
                setTextColor(border)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
            }
            frame.addView(ring)
            frame.addView(numView)
            countdownRing = ring
            countdownLabel = numView
            contentRow.addView(
                frame,
                LinearLayout.LayoutParams(countBoxSize, countBoxSize).apply {
                    marginStart = (10 * density).toInt()
                }
            )
        }

        card.addView(contentRow)

        val wrapperView: View = if (isWird) {
            val inlineRow = LinearLayout(appContext).apply {
                orientation = LinearLayout.HORIZONTAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
                gravity = Gravity.CENTER_VERTICAL
            }
            inlineRow.addView(card)

            val laterCol = LinearLayout(appContext).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                setPadding((8 * density).toInt(), 0, 0, 0)
            }
            val laterBtn = TextView(appContext).apply {
                this.text = "لاحقاً"
                textSize = 11.5f
                setTextColor(border)
                gravity = Gravity.CENTER
                typeface = resolveTypeface(fontFamily, true)
                setPadding((14 * density).toInt(), (7 * density).toInt(), (14 * density).toInt(), (7 * density).toInt())
                background = GradientDrawable().apply {
                    setColor(surface)
                    cornerRadius = 99f * density
                    setStroke((1.5f * density).toInt().coerceAtLeast(1), border)
                }
                setOnClickListener {
                    DhikrOverlayScheduler.scheduleOneOff(appContext, DhikrOverlayScheduler.WIRD_ID, snoozeMinutes)
                    hideOverlay()
                }
            }
            val closeBtn = TextView(appContext).apply {
                this.text = "✕"
                textSize = 12f
                setTextColor(text)
                gravity = Gravity.CENTER
                typeface = Typeface.DEFAULT_BOLD
                setPadding((8 * density).toInt(), (4 * density).toInt(), (8 * density).toInt(), (4 * density).toInt())
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(surface)
                    setStroke((1.1f * density).toInt().coerceAtLeast(1), (border and 0x00FFFFFF) or 0x66000000)
                }
                setOnClickListener { hideOverlay() }
            }
            laterCol.addView(laterBtn)
            laterCol.addView(
                closeBtn,
                LinearLayout.LayoutParams((28 * density).toInt(), (28 * density).toInt()).apply {
                    topMargin = (6 * density).toInt()
                }
            )
            inlineRow.addView(laterCol)
            inlineRow
        } else {
            card
        }

        card.setOnClickListener {
            if (isWird) {
                decrementWird(appContext, bodyView, countdownRing, countdownLabel, sizeScale)
            } else if (sectionKey.isNotEmpty()) {
                openSection(appContext, sectionKey)
                hideOverlay()
            } else {
                hideOverlay()
            }
        }

        val rootView: View = if (isHangingThread) {
            val hangerWrapper = LinearLayout(appContext).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
            }
            val cord = View(appContext).apply {
                background = GradientDrawable().apply {
                    setColor(border)
                }
            }
            val knot = View(appContext).apply {
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(iconColor)
                    setStroke((1.5f * density).toInt().coerceAtLeast(1), Color.WHITE)
                }
            }
            hangerWrapper.addView(
                cord,
                LinearLayout.LayoutParams((2.5f * density).toInt().coerceAtLeast(2), (32 * density).toInt())
            )
            hangerWrapper.addView(
                knot,
                LinearLayout.LayoutParams((9 * density).toInt(), (9 * density).toInt()).apply {
                    bottomMargin = (-4 * density).toInt()
                }
            )
            hangerWrapper.addView(wrapperView)
            hangerWrapper
        } else {
            wrapperView
        }

        try {
            overlayView = rootView
            wm.addView(rootView, params)
            startProgressiveHighlight(bodyView, body, text, progressiveHighlight)

            if (!isWird) {
                val dismissTask = Runnable { hideOverlay() }
                autoDismissRunnable = dismissTask
                mainHandler.postDelayed(dismissTask, durationSeconds * 1000L)
            }
        } catch (error: Exception) {
            Log.e("DhikrOverlayReceiver", "Window overlay failed; using notification fallback", error)
            hideOverlay()
            showFallbackNotification(appContext, title, body, 8160, sectionKey)
        }
    }

    private fun showFallbackNotification(
        context: Context,
        title: String,
        body: String,
        id: Int,
        sectionKey: String
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) return

        try {
            val channelId = "dhikr_overlay_fallback_v1"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                manager.createNotificationChannel(
                    NotificationChannel(channelId, "تنبيهات الأذكار", NotificationManager.IMPORTANCE_HIGH)
                )
            }
            val category = when (sectionKey.lowercase()) {
                "morning", "الصباح" -> 1
                "evening", "المساء" -> 2
                "friday", "الجمعة" -> 5
                else -> 0
            }
            val openIntent = Intent(context, MainActivity::class.java).apply {
                putExtra("categoryIndex", category)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            val pending = PendingIntent.getActivity(
                context, id.coerceAtLeast(0) + 20000, openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val notification = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title.ifBlank { "ذكر الله" })
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(pending)
                .build()
            NotificationManagerCompat.from(context).notify(id.coerceAtLeast(0) + 20000, notification)
        } catch (error: Exception) {
            Log.e("DhikrOverlayReceiver", "Fallback notification failed", error)
        }
    }

    private fun actionPill(context: Context, label: String, color: Int, onClick: () -> Unit): View {
        return TextView(context).apply {
            text = label
            textSize = 12f
            setTextColor(color)
            gravity = Gravity.CENTER
            typeface = Typeface.DEFAULT_BOLD
            setPadding(20, 10, 20, 10)
            val bg = GradientDrawable().apply {
                setColor((color and 0x00FFFFFF) or 0x18000000)
                cornerRadius = 28f
                setStroke(1, color)
            }
            background = bg
            setOnClickListener { onClick() }
            val params = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = 6 }
            layoutParams = params
        }
    }

    private fun openSection(context: Context, sectionKey: String) {
        val category = when (sectionKey.lowercase()) {
            "morning", "الصباح" -> 1
            "evening", "المساء" -> 2
            "friday", "الجمعة" -> 5
            else -> 0
        }
        val intent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.muslim_adhkar.OPEN_SECTION"
            putExtra("categoryIndex", category)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        try { context.startActivity(intent) } catch (_: Exception) { }
    }

    private fun decrementWird(
        context: Context,
        bodyView: TextView,
        ring: CircularRingView?,
        label: TextView?,
        sizeScale: Float
    ) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val raw = prefs.getString("flutter.wird_countdown_state_v2", null) ?: return
        try {
            val state = JSONObject(raw)
            var target = state.optInt("targetCount", 100).coerceAtLeast(1)
            var remaining = state.optInt("remainingCount", target).coerceIn(0, target)
            if (remaining > 1) {
                remaining--
            } else {
                val itemListRaw = prefs.getString("flutter.wird_items_sync_v1", "[]") ?: "[]"
                val items = JSONArray(itemListRaw)
                if (items.length() > 0) {
                    val currentId = state.optString("itemId", "")
                    var currentIndex = -1
                    for (index in 0 until items.length()) {
                        if (items.optJSONObject(index)?.optString("id") == currentId) {
                            currentIndex = index
                            break
                        }
                    }
                    val nextIndex = if (currentIndex < 0) 0 else (currentIndex + 1) % items.length()
                    val next = items.getJSONObject(nextIndex)
                    target = next.optInt("targetCount", target).coerceAtLeast(1)
                    remaining = target
                    state.put("itemId", next.optString("id", "w_default"))
                    state.put("text", next.optString("text", "سبحان الله"))
                } else {
                    remaining = 0
                }
            }
            val nextText = state.optString("text", "سبحان الله")
            state.put("targetCount", target)
            state.put("remainingCount", remaining)
            state.put("updatedAt", System.currentTimeMillis())
            prefs.edit().putString("flutter.wird_countdown_state_v2", state.toString()).apply()
            updateWirdTabState(prefs, nextText, remaining, target)
            bodyView.text = nextText
            ring?.progressFraction = remaining.toFloat() / target.coerceAtLeast(1).toFloat()
            label?.text = "$remaining"
            label?.animate()?.scaleX(1.18f)?.scaleY(1.18f)?.setDuration(80L)?.withEndAction {
                label.animate()?.scaleX(1f)?.scaleY(1f)?.setDuration(80L)?.start()
            }?.start()
        } catch (_: Exception) { }
    }

    private fun updateWirdTabState(
        prefs: SharedPreferences,
        text: String,
        remaining: Int,
        target: Int
    ) {
        try {
            val raw = prefs.getString("flutter.azkari_notif_tab_state_v1", null) ?: return
            val tabState = JSONObject(raw)
            tabState.put("selectedWirdText", text)
            tabState.put("wirdRemainingCount", remaining)
            tabState.put("wirdTargetCount", target)
            prefs.edit().putString("flutter.azkari_notif_tab_state_v1", tabState.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun playConfiguredFeedback(prefs: SharedPreferences, context: Context) {
        val vibrationEnabled = prefs.getBoolean("flutter.notifVibrationEnabled", false)
        val soundEnabled = prefs.getBoolean("flutter.notifSoundEnabled", false)
        if (vibrationEnabled) {
            try {
                val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrator.vibrate(VibrationEffect.createOneShot(120, VibrationEffect.DEFAULT_AMPLITUDE))
                } else {
                    @Suppress("DEPRECATION")
                    vibrator.vibrate(120)
                }
            } catch (_: Exception) { }
        }
        if (soundEnabled) {
            try {
                RingtoneManager.getRingtone(
                    context,
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                )?.play()
            } catch (_: Exception) { }
        }
    }
}
