package com.example.muslim_adhkar

import android.Manifest
import android.animation.AnimatorSet
import android.animation.ObjectAnimator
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
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.LayerDrawable
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.text.Layout
import android.text.Spannable
import android.text.SpannableString
import android.text.style.ForegroundColorSpan
import android.util.Log
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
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

        private const val CIRCLE_POS_X_KEY = "azkari_circle_pos_x_v1"
        private const val CIRCLE_POS_Y_KEY = "azkari_circle_pos_y_v1"

        private val HIGHLIGHT_PALETTE = intArrayOf(
            0xFFE11D48.toInt(), // قرمزي واضح
            0xFF0D9488.toInt(), // فيروزي عميق
            0xFFD97706.toInt(), // ذهبي دافئ
            0xFF2563EB.toInt(), // أزرق ملكي
            0xFF7C3AED.toInt(), // بنفسجي
            0xFF059669.toInt()  // زمردي
        )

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
                    view.animate().cancel()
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
            prefs.edit().putLong("flutter.azkari_last_periodic_ms_v1", nowMs).commit()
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
            extras == null -> 0.85f
            extras.containsKey("sizeScale") -> when (val v = extras.get("sizeScale")) {
                is Float -> v
                is Double -> v.toFloat()
                is Int -> v.toFloat()
                else -> 0.85f
            }
            extras.containsKey("scale") -> when (val v = extras.get("scale")) {
                is Double -> v.toFloat()
                is Float -> v
                is Int -> v.toFloat()
                else -> 0.85f
            }
            else -> 0.85f
        }

        val normalizedScale = if (rawScale > 3.0f) rawScale / 100f else rawScale
        val sizeScale = normalizedScale.coerceIn(0.65f, 1.35f)

        val shapeIndex = intent.getIntExtra("shapeIndex", 0)
        val placement = intent.getStringExtra("placement") ?: "أعلى الشاشة"
        val sideAlignment = intent.getStringExtra("sideAlignment") ?: "وسط"
        val colorName = intent.getStringExtra("colorName") ?: "فيروزي"
        val iconShapeName = intent.getStringExtra("iconShapeName") ?: "هلال"
        val fontFamily = intent.getStringExtra("fontFamily") ?: "Cairo"
        val decorated = intent.getBooleanExtra("decoration", intent.getBooleanExtra("showOrnaments", true))
        val progressiveHighlight = intent.getBooleanExtra(
            "progressiveHighlight",
            prefs.getBoolean("flutter.progressiveHighlightEnabled", true)
        )
        val highlightSpeedMs = intent.getIntExtra(
            "highlightSpeedMs",
            prefs.getInt("flutter.highlightSpeedMs", 230)
        ).coerceIn(90, 650)
        val extraHighlightColor = intent.getIntExtra(
            "highlightColor",
            prefs.getInt("flutter.highlightColorValue", 0)
        )
        val borderLineStyle = intent.getIntExtra(
            "borderLineStyle",
            prefs.getInt("flutter.borderLineStyle", if (decorated) 1 else 0)
        )
        val durationSeconds = intent.getIntExtra("durationSeconds", 12).coerceIn(4, 300)
        val snoozeMinutes = intent.getIntExtra("snoozeMinutes", 60).coerceIn(15, 180)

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

        val resolvedHighlightColor = resolveHighlightColor(
            requested = extraHighlightColor,
            surface = templateColor,
            accent = accentColor,
            text = textColor,
            prefs = prefs
        )

        playConfiguredFeedback(prefs, context)

        if (overlayType == "circle") {
            showCircleAudioOverlay(
                context = context,
                title = rawTitle,
                body = body,
                sideAlignment = sideAlignment,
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
                borderLineStyle = borderLineStyle,
                progressiveHighlight = progressiveHighlight,
                highlightColor = resolvedHighlightColor,
                highlightSpeedMs = highlightSpeedMs,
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

    private fun resolveHighlightColor(
        requested: Int,
        surface: Int,
        accent: Int,
        text: Int,
        prefs: SharedPreferences
    ): Int {
        if (requested != 0) return requested
        val idx = prefs.getInt("flutter.azkari_hl_palette_idx_v1", 0)
        prefs.edit().putInt("flutter.azkari_hl_palette_idx_v1", (idx + 1) % HIGHLIGHT_PALETTE.size).apply()
        val candidate = HIGHLIGHT_PALETTE[idx % HIGHLIGHT_PALETTE.size]
        val isDarkSurface = Color.luminance(surface) < 0.35f
        return if (isDarkSurface && Color.luminance(candidate) < 0.35f) {
            0xFF34D399.toInt()
        } else if (candidate == text) {
            if (accent != text) accent else 0xFFE11D48.toInt()
        } else {
            candidate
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
            "Amiri" -> Typeface.create("sans-serif-medium", style)
            "Cairo" -> Typeface.create("sans-serif-medium", style)
            "Tajawal" -> Typeface.create("sans-serif", style)
            "Almarai" -> Typeface.create("sans-serif-black", style)
            else -> Typeface.create("sans-serif-medium", style)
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
            Gravity.TOP -> (34 * density).toInt()
            else -> 0
        }
        val xOffset = if (horizontal == Gravity.CENTER_HORIZONTAL) 0 else (10 * density).toInt()
        return Triple(vertical or horizontal, xOffset, yOffset)
    }

    private fun resolveShapeBackground(
        shapeIndex: Int,
        surface: Int,
        border: Int,
        decorated: Boolean,
        borderLineStyle: Int,
        density: Float
    ): Drawable {
        val baseStroke = ((if (decorated) 2.0f else 1.3f) * density).toInt().coerceAtLeast(1)
        val radiusPx = when (shapeIndex) {
            0 -> 999f * density   // كبسولة عائمة أنيقة
            1 -> 18f * density    // بطاقة مستديرة ناعمة
            2 -> 10f * density    // إطار مربع مزخرف
            3 -> 999f * density   // دائرة تفاعلية أنيقة
            else -> 20f * density // نازل بخيط متأرجح
        }

        val outer = GradientDrawable().apply {
            if (shapeIndex == 3) shape = GradientDrawable.OVAL
            setColor(surface)
            if (shapeIndex != 3) cornerRadius = radiusPx
            val strokeWidth = if (shapeIndex == 2 || borderLineStyle == 2) {
                baseStroke + (1 * density).toInt()
            } else {
                baseStroke
            }
            setStroke(strokeWidth, border)
        }

        // دعم الخط المزدوج الأنيق (borderLineStyle == 1 أو الشكل المربع/الدائري المزخرف)
        if (borderLineStyle == 1 || (decorated && (shapeIndex == 2 || shapeIndex == 3))) {
            val innerColor = (border and 0x00FFFFFF) or 0x55000000
            val inner = GradientDrawable().apply {
                if (shapeIndex == 3) shape = GradientDrawable.OVAL
                setColor(Color.TRANSPARENT)
                if (shapeIndex != 3) cornerRadius = (radiusPx - 3f * density).coerceAtLeast(4f * density)
                setStroke((1f * density).toInt().coerceAtLeast(1), innerColor)
            }
            val inset = (3.5f * density).toInt()
            return LayerDrawable(arrayOf(outer, inner)).apply {
                setLayerInset(1, inset, inset, inset, inset)
            }
        }

        return outer
    }

    private fun startProgressiveHighlight(
        bodyView: TextView,
        fullText: String,
        originalTextColor: Int,
        highlightColor: Int,
        wordDelayMs: Int,
        enabled: Boolean
    ) {
        highlightRunnable?.let { mainHandler.removeCallbacks(it) }
        highlightRunnable = null
        bodyView.setTextColor(originalTextColor)
        bodyView.text = fullText
        if (!enabled || fullText.isEmpty()) return

        val wordEnds = Regex("\\S+").findAll(fullText).map { it.range.last + 1 }.toList()
        if (wordEnds.isEmpty()) return

        var wordIndex = 0
        var finishingPass = false
        val stepMs = wordDelayMs.toLong().coerceIn(90L, 650L)

        val runnable = object : Runnable {
            override fun run() {
                if (overlayView == null) return
                if (finishingPass) {
                    bodyView.text = fullText
                    bodyView.setTextColor(originalTextColor)
                    highlightRunnable = null
                    return
                }
                val end = wordEnds[wordIndex].coerceIn(0, fullText.length)
                val span = SpannableString(fullText)
                if (end > 0) {
                    span.setSpan(
                        ForegroundColorSpan(highlightColor),
                        0,
                        end,
                        Spannable.SPAN_EXCLUSIVE_EXCLUSIVE
                    )
                }
                bodyView.text = span
                if (wordIndex + 1 < wordEnds.size) {
                    wordIndex++
                    mainHandler.postDelayed(this, stepMs)
                } else {
                    finishingPass = true
                    mainHandler.postDelayed(this, 600L)
                }
            }
        }
        highlightRunnable = runnable
        mainHandler.postDelayed(runnable, 180L)
    }

    private fun showCircleAudioOverlay(
        context: Context,
        title: String,
        body: String,
        sideAlignment: String,
        fontFamily: String,
        sectionKey: String,
        audioAsset: String
    ) {
        hideOverlay()
        val appContext = context.applicationContext
        val wm = appContext.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        windowManager = wm
        val density = appContext.resources.displayMetrics.density
        val screenWidth = appContext.resources.displayMetrics.widthPixels
        val screenHeight = appContext.resources.displayMetrics.heightPixels
        val prefs = appContext.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val orbSizePx = (82 * density).toInt()
        val defaultX = if (sideAlignment == "يسار") {
            (12 * density).toInt()
        } else {
            (screenWidth - orbSizePx - (24 * density).toInt()).coerceAtLeast(0)
        }
        val defaultY = (screenHeight / 2) - (orbSizePx / 2)

        val savedX = prefs.getInt(CIRCLE_POS_X_KEY, defaultX).coerceIn(0, (screenWidth - orbSizePx).coerceAtLeast(0))
        val savedY = prefs.getInt(CIRCLE_POS_Y_KEY, defaultY).coerceIn(0, (screenHeight - orbSizePx * 2).coerceAtLeast(0))

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = savedX
            y = savedY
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

        val centerBtnSize = (52 * density).toInt()
        var started = false
        val playCircle = TextView(appContext).apply {
            this.text = if (audioAsset.isNotEmpty()) "▶" else "📖"
            textSize = 21f
            setTextColor(0xFF07111E.toInt())
            gravity = Gravity.CENTER
            typeface = Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(neonAccent)
                setStroke((1.5f * density).toInt().coerceAtLeast(1), Color.WHITE)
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
        }
        rootContainer.addView(
            labelChip,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = (5 * density).toInt()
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
                topMargin = (5 * density).toInt()
            }
        )

        val triggerPlayAction = {
            if (audioAsset.isEmpty()) {
                if (sectionKey.isNotEmpty()) openSection(appContext, sectionKey)
                hideOverlay()
            } else {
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

        val triggerOpenAction = {
            if (sectionKey.isNotEmpty()) openSection(appContext, sectionKey)
            hideOverlay()
        }

        val touchSlop = ViewConfiguration.get(appContext).scaledTouchSlop
        fun attachDraggableTouch(target: View, onShortTap: () -> Unit) {
            var downRawX = 0f
            var downRawY = 0f
            var startX = 0
            var startY = 0
            var dragging = false
            var longPressed = false
            var longPressTask: Runnable? = null

            target.setOnTouchListener { v, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        downRawX = event.rawX
                        downRawY = event.rawY
                        startX = params.x
                        startY = params.y
                        dragging = false
                        longPressed = false
                        val lpTask = Runnable {
                            longPressed = true
                            dragging = true
                            rootContainer.animate().scaleX(1.06f).scaleY(1.06f).setDuration(100L).start()
                        }
                        longPressTask = lpTask
                        mainHandler.postDelayed(lpTask, 220L)
                        true
                    }
                    MotionEvent.ACTION_MOVE -> {
                        val dx = (event.rawX - downRawX).toInt()
                        val dy = (event.rawY - downRawY).toInt()
                        if (!dragging && (kotlin.math.abs(dx) > touchSlop || kotlin.math.abs(dy) > touchSlop)) {
                            longPressTask?.let { mainHandler.removeCallbacks(it) }
                            dragging = true
                        }
                        if (dragging) {
                            params.x = (startX + dx).coerceIn(0, (screenWidth - orbSizePx).coerceAtLeast(0))
                            params.y = (startY + dy).coerceIn(0, (screenHeight - orbSizePx).coerceAtLeast(0))
                            try {
                                wm.updateViewLayout(rootContainer, params)
                            } catch (_: Exception) {
                            }
                        }
                        true
                    }
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                        longPressTask?.let { mainHandler.removeCallbacks(it) }
                        rootContainer.animate().scaleX(1f).scaleY(1f).setDuration(100L).start()
                        if (dragging || longPressed) {
                            prefs.edit()
                                .putInt(CIRCLE_POS_X_KEY, params.x)
                                .putInt(CIRCLE_POS_Y_KEY, params.y)
                                .apply()
                        } else if (event.actionMasked == MotionEvent.ACTION_UP) {
                            v.performClick()
                            onShortTap()
                        }
                        true
                    }
                    else -> false
                }
            }
        }

        attachDraggableTouch(playCircle, triggerPlayAction)
        attachDraggableTouch(orbFrame, triggerPlayAction)
        attachDraggableTouch(labelChip, triggerOpenAction)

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
        borderLineStyle: Int,
        progressiveHighlight: Boolean,
        highlightColor: Int,
        highlightSpeedMs: Int,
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
        val screenHeightPx = appContext.resources.displayMetrics.heightPixels

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

        val isCircleMedallion = shapeIndex == 3
        val isHangingThread = shapeIndex == 4

        val (targetGravity, xOff, yOff) = resolveCombinedGravity(
            placement = placement,
            sideAlignment = sideAlignment,
            forceTop = isHangingThread,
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
            body.length <= 36 -> 1.0f
            body.length <= 75 -> 0.94f
            body.length <= 135 -> 0.88f
            else -> 0.82f
        }
        val dynamicTextSize = (15.0f * sizeScale * lengthFactor).coerceIn(11.5f, 21f)

        val padH = (13f * sizeScale * density).toInt()
        val padV = (7f * sizeScale * density).toInt()
        val reservedForWirdSide = if (isWird) (76f * density).toInt() else 0
        val maxCardWidth = ((screenWidthPx * 0.92f).toInt() - reservedForWirdSide)
            .coerceAtLeast((210 * density).toInt())

        val badgeSize = (24f * sizeScale * density).toInt()
            .coerceIn((20 * density).toInt(), (32 * density).toInt())

        val bodyView = TextView(appContext).apply {
            this.text = body
            textSize = dynamicTextSize
            setTextColor(text)
            typeface = resolveTypeface(fontFamily, false)
            gravity = if (isCircleMedallion) Gravity.CENTER else (Gravity.CENTER_VERTICAL or Gravity.START)
            setLineSpacing(1.5f * density, 1.06f)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                breakStrategy = Layout.BREAK_STRATEGY_BALANCED
                hyphenationFrequency = Layout.HYPHENATION_FREQUENCY_NONE
            }
        }

        val card: LinearLayout
        var countdownRing: CircularRingView? = null
        var countdownLabel: TextView? = null

        if (isCircleMedallion) {
            val circleDiameter = ((132f + (body.length.coerceAtMost(95) * 0.48f)) * sizeScale * density)
                .toInt()
                .coerceIn((120 * density).toInt(), (screenWidthPx * 0.56f).toInt())

            card = LinearLayout(appContext).apply {
                orientation = LinearLayout.VERTICAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
                gravity = Gravity.CENTER
                setPadding((14 * density).toInt(), (12 * density).toInt(), (14 * density).toInt(), (12 * density).toInt())
                background = resolveShapeBackground(shapeIndex, surface, border, decorated, borderLineStyle, density)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val shadowColor = (border and 0x00FFFFFF) or 0x77000000.toInt()
                    outlineSpotShadowColor = shadowColor
                    outlineAmbientShadowColor = shadowColor
                }
                elevation = 10f * density
            }

            val topIcon = TextView(appContext).apply {
                this.text = resolveIconGlyph(iconShapeName)
                textSize = (14f * sizeScale).coerceIn(11f, 18f)
                setTextColor(Color.WHITE)
                gravity = Gravity.CENTER
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(iconColor)
                }
            }
            card.addView(
                topIcon,
                LinearLayout.LayoutParams(badgeSize, badgeSize).apply {
                    bottomMargin = (5 * density).toInt()
                }
            )

            bodyView.maxWidth = (circleDiameter - (30 * density).toInt()).coerceAtLeast((80 * density).toInt())
            bodyView.textSize = (dynamicTextSize * 0.88f).coerceIn(10.5f, 17f)
            card.addView(bodyView)

            if (isWird) {
                val countChip = TextView(appContext).apply {
                    this.text = "$wirdRemaining"
                    textSize = 11.5f
                    setTextColor(border)
                    typeface = Typeface.DEFAULT_BOLD
                    gravity = Gravity.CENTER
                }
                countdownLabel = countChip
                card.addView(
                    countChip,
                    LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply { topMargin = (3 * density).toInt() }
                )
            }

            card.layoutParams = LinearLayout.LayoutParams(circleDiameter, circleDiameter)
        } else {
            card = LinearLayout(appContext).apply {
                orientation = LinearLayout.VERTICAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
                gravity = Gravity.CENTER
                setPadding(padH, padV, padH, padV)
                background = resolveShapeBackground(shapeIndex, surface, border, decorated, borderLineStyle, density)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val shadowAlpha = if (decorated || borderLineStyle == 2) 0x66000000.toInt() else 0x33000000.toInt()
                    val shadowColor = (border and 0x00FFFFFF) or shadowAlpha
                    outlineSpotShadowColor = shadowColor
                    outlineAmbientShadowColor = shadowColor
                }
                elevation = (if (decorated || borderLineStyle == 2) 9f else 5f) * density
            }

            val contentRow = LinearLayout(appContext).apply {
                orientation = LinearLayout.HORIZONTAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
                gravity = Gravity.CENTER_VERTICAL
            }

            val iconBadge = TextView(appContext).apply {
                this.text = resolveIconGlyph(iconShapeName)
                textSize = (12.5f * sizeScale).coerceIn(10.5f, 16f)
                setTextColor(Color.WHITE)
                gravity = Gravity.CENTER
                background = GradientDrawable().apply {
                    shape = if (shapeIndex == 2) GradientDrawable.RECTANGLE else GradientDrawable.OVAL
                    if (shapeIndex == 2) cornerRadius = 7f * density
                    setColor(iconColor)
                }
            }
            contentRow.addView(
                iconBadge,
                LinearLayout.LayoutParams(badgeSize, badgeSize).apply {
                    marginEnd = (8 * density).toInt()
                }
            )

            val wirdReserve = if (isWird) (52 * density).toInt() else 0
            bodyView.maxWidth = (maxCardWidth - badgeSize - wirdReserve - (padH * 2) - (12 * density).toInt())
                .coerceAtLeast((130 * density).toInt())
            contentRow.addView(bodyView)

            if (isWird) {
                val countBoxSize = (40f * sizeScale.coerceIn(0.85f, 1.15f) * density).toInt()
                val frame = FrameLayout(appContext)
                val ring = CircularRingView(
                    appContext,
                    fillColor = (border and 0x00FFFFFF) or 0x1A000000,
                    trackColor = (border and 0x00FFFFFF) or 0x33000000,
                    ringColor = border,
                    ringStrokePx = 2.8f * density
                ).apply {
                    progressFraction = wirdRemaining.toFloat() / wirdTarget.coerceAtLeast(1).toFloat()
                }
                val numView = TextView(appContext).apply {
                    this.text = "$wirdRemaining"
                    textSize = (12.5f * sizeScale.coerceIn(0.85f, 1.1f))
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
                        marginStart = (8 * density).toInt()
                    }
                )
            }

            card.addView(contentRow)
        }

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
                setPadding((6 * density).toInt(), 0, 0, 0)
            }
            val laterBtn = TextView(appContext).apply {
                this.text = "لاحقاً"
                textSize = 11.5f
                setTextColor(border)
                gravity = Gravity.CENTER
                typeface = resolveTypeface(fontFamily, true)
                setPadding((12 * density).toInt(), (6 * density).toInt(), (12 * density).toInt(), (6 * density).toInt())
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
                textSize = 11.5f
                setTextColor(text)
                gravity = Gravity.CENTER
                typeface = Typeface.DEFAULT_BOLD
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
                LinearLayout.LayoutParams((26 * density).toInt(), (26 * density).toInt()).apply {
                    topMargin = (5 * density).toInt()
                }
            )
            inlineRow.addView(laterCol)
            inlineRow
        } else {
            card
        }

        card.setOnClickListener {
            if (isCircleMedallion) {
                card.animate().scaleX(0.92f).scaleY(0.92f).setDuration(70L).withEndAction {
                    card.animate().scaleX(1f).scaleY(1f).setDuration(140L).setInterpolator(OvershootInterpolator()).start()
                }.start()
            }
            if (isWird) {
                decrementWird(appContext, bodyView, countdownRing, countdownLabel)
            } else if (sectionKey.isNotEmpty()) {
                openSection(appContext, sectionKey)
                hideOverlay()
            } else {
                hideOverlay()
            }
        }

        val rootView: View = if (isHangingThread) {
            val cordLengthPx = when (placement) {
                "وسط الشاشة" -> (screenHeightPx * 0.30f).toInt()
                "أسفل الشاشة" -> (screenHeightPx * 0.62f).toInt()
                else -> (26 * density).toInt()
            }
            val hangerWrapper = LinearLayout(appContext).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER_HORIZONTAL
                clipChildren = false
                clipToPadding = false
            }
            val anchorCap = View(appContext).apply {
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(border)
                }
            }
            val cord = View(appContext).apply {
                background = GradientDrawable(
                    GradientDrawable.Orientation.TOP_BOTTOM,
                    intArrayOf(border, iconColor)
                ).apply {
                    cornerRadius = 4f * density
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
                anchorCap,
                LinearLayout.LayoutParams((8 * density).toInt(), (4 * density).toInt())
            )
            hangerWrapper.addView(
                cord,
                LinearLayout.LayoutParams((2.5f * density).toInt().coerceAtLeast(2), cordLengthPx)
            )
            hangerWrapper.addView(
                knot,
                LinearLayout.LayoutParams((10 * density).toInt(), (10 * density).toInt()).apply {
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

            if (isHangingThread) {
                rootView.post {
                    rootView.pivotX = rootView.width / 2f
                    rootView.pivotY = 0f
                    ObjectAnimator.ofFloat(
                        rootView,
                        "rotation",
                        -4.2f, 3.6f, -2.2f, 1.5f, -0.7f, 0f
                    ).apply {
                        duration = 1900L
                        interpolator = DecelerateInterpolator()
                        start()
                    }
                }
            } else if (isCircleMedallion) {
                rootView.scaleX = 0.72f
                rootView.scaleY = 0.72f
                rootView.alpha = 0f
                AnimatorSet().apply {
                    playTogether(
                        ObjectAnimator.ofFloat(rootView, "scaleX", 0.72f, 1.05f, 1f),
                        ObjectAnimator.ofFloat(rootView, "scaleY", 0.72f, 1.05f, 1f),
                        ObjectAnimator.ofFloat(rootView, "alpha", 0f, 1f)
                    )
                    duration = 380L
                    interpolator = OvershootInterpolator(1.2f)
                    start()
                }
            }

            startProgressiveHighlight(
                bodyView = bodyView,
                fullText = body,
                originalTextColor = text,
                highlightColor = highlightColor,
                wordDelayMs = highlightSpeedMs,
                enabled = progressiveHighlight
            )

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
        label: TextView?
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
