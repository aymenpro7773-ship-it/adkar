package com.example.muslim_adhkar

import android.app.AlarmManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.KeyEvent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val overlayChannel = "muslim_adhkar/overlay_channel"
    private val adhanChannel = "muslim_adhkar/adhan_channel"
    private var overlayMethodChannel: MethodChannel? = null

    private var pendingOverlay: Map<*, *>? = null
    private var pendingCategoryIndex: Int = -1
    private var overlayPermissionOnPreviousResume: Boolean? = null
    private var exactAlarmOnPreviousResume: Boolean? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val overlayMethod = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            overlayChannel
        )
        overlayMethodChannel = overlayMethod
        overlayMethod.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasOverlayPermission" -> {
                    result.success(hasOverlayPermission())
                }

                "hasExactAlarmPermission" -> {
                    result.success(canScheduleExactAlarms())
                }

                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }

                "requestIgnoreBatteryOptimizations" -> {
                    result.success(requestIgnoreBatteryOptimizations())
                }

                "consumePendingSection" -> {
                    val idx = pendingCategoryIndex
                    pendingCategoryIndex = -1
                    result.success(idx)
                }

                "requestExactAlarmPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        !canScheduleExactAlarms()
                    ) {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("EXACT_ALARM_SETTINGS_ERROR", e.message, null)
                        }
                    } else {
                        result.success(true)
                    }
                }

                "requestOverlayPermission" -> {
                    if (hasOverlayPermission()) {
                        result.success(true)
                    } else {
                        requestDrawOverlayPermission()
                        result.success(false)
                    }
                }

                "scheduleDailyWirdOverlay" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.success(false)
                    } else {
                        val colorName = args["colorName"]?.toString() ?: "ذهبي"
                        val palette = resolveColorsFromName(colorName)
                        val primaryCol = (args["primaryColor"] as? Number)?.toInt() ?: palette[0]
                        val templateCol = (args["templateColor"] as? Number)?.toInt()
                            ?: (args["surfaceColor"] as? Number)?.toInt()
                            ?: palette[1]
                        val borderCol = (args["borderColor"] as? Number)?.toInt() ?: palette[2]
                        val textCol = (args["textColor"] as? Number)?.toInt() ?: palette[3]
                        val iconCol = (args["iconColor"] as? Number)?.toInt() ?: primaryCol
                        DhikrOverlayScheduler.schedule(
                            context = this,
                            id = DhikrOverlayScheduler.WIRD_ID,
                            hour = (args["hour"] as? Number)?.toInt() ?: 20,
                            minute = (args["minute"] as? Number)?.toInt() ?: 0,
                            title = "ورد اليوم",
                            body = args["body"]?.toString() ?: "سبحان الله",
                            primaryColor = primaryCol,
                            surfaceColor = templateCol,
                            borderColor = borderCol,
                            textColor = textCol,
                            iconColor = iconCol,
                            fontFamily = args["fontFamily"]?.toString() ?: "Amiri",
                            isCompact = true,
                            style = "compact",
                            placement = args["placement"]?.toString() ?: "أعلى الشاشة",
                            sideAlignment = args["sideAlignment"]?.toString() ?: "وسط",
                            shapeIndex = (args["shapeIndex"] as? Number)?.toInt() ?: 0,
                            iconShapeName = args["iconShapeName"]?.toString() ?: "هلال",
                            showOrnaments = args["decoration"] as? Boolean ?: true,
                            allowLater = false,
                            scale = (args["scale"] as? Number)?.toDouble() ?: 0.72,
                            durationSeconds = (args["durationSeconds"] as? Number)?.toInt() ?: 12,
                            isWird = true,
                            snoozeMinutes = (args["snoozeMinutes"] as? Number)?.toInt() ?: 30,
                            progressiveHighlight = args["progressiveHighlight"] as? Boolean ?: true
                        )
                        result.success(true)
                    }
                }

                "scheduleWirdSnooze" -> {
                    val minutes = (call.argument<Number>("minutes")?.toInt() ?: 30).coerceIn(5, 240)
                    DhikrOverlayScheduler.scheduleOneOff(this, DhikrOverlayScheduler.WIRD_ID, minutes)
                    result.success(true)
                }

                "schedulePeriodicOverlay" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.success(false)
                    } else {
                        val colorName = args["colorName"]?.toString() ?: "فيروزي"
                        val palette = resolveColorsFromName(colorName)
                        val primaryCol = (args["primaryColor"] as? Number)?.toInt() ?: palette[0]
                        val templateCol = (args["templateColor"] as? Number)?.toInt()
                            ?: (args["surfaceColor"] as? Number)?.toInt()
                            ?: palette[1]
                        val borderCol = (args["borderColor"] as? Number)?.toInt() ?: palette[2]
                        val textCol = (args["textColor"] as? Number)?.toInt() ?: palette[3]
                        val iconCol = (args["iconColor"] as? Number)?.toInt() ?: primaryCol
                        DhikrOverlayScheduler.schedulePeriodic(
                            context = this,
                            intervalMinutes = (args["intervalMinutes"] as? Number)?.toInt() ?: 15,
                            primaryColor = primaryCol,
                            surfaceColor = templateCol,
                            borderColor = borderCol,
                            textColor = textCol,
                            iconColor = iconCol,
                            placement = args["placement"]?.toString() ?: "أعلى الشاشة",
                            sideAlignment = args["sideAlignment"]?.toString() ?: "وسط",
                            shapeIndex = (args["shapeIndex"] as? Number)?.toInt() ?: 0,
                            iconShapeName = args["iconShapeName"]?.toString() ?: "هلال",
                            fontFamily = args["fontFamily"]?.toString() ?: "Amiri",
                            showOrnaments = args["decoration"] as? Boolean ?: true,
                            scale = (args["scale"] as? Number)?.toDouble() ?: 0.72,
                            durationSeconds = (args["durationSeconds"] as? Number)?.toInt() ?: 12,
                            progressiveHighlight = args["progressiveHighlight"] as? Boolean ?: true
                        )
                        result.success(true)
                    }
                }

                "cancelPeriodicOverlay" -> {
                    DhikrOverlayScheduler.cancel(this, DhikrOverlayScheduler.PERIODIC_ID)
                    result.success(true)
                }

                "scheduleCircularOverlay" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.success(false)
                    } else {
                        val kind = args["overlayType"]?.toString() ?: "circle"
                        val colorName = args["colorName"]?.toString() ?: "ذهبي"
                        val palette = resolveColorsFromName(colorName)
                        val primaryCol = (args["primaryColor"] as? Number)?.toInt() ?: palette[0]
                        val templateCol = (args["templateColor"] as? Number)?.toInt()
                            ?: (args["surfaceColor"] as? Number)?.toInt()
                            ?: palette[1]
                        val borderCol = (args["borderColor"] as? Number)?.toInt() ?: palette[2]
                        val textCol = (args["textColor"] as? Number)?.toInt() ?: palette[3]
                        val iconCol = (args["iconColor"] as? Number)?.toInt() ?: primaryCol
                        DhikrOverlayScheduler.schedule(
                            context = this,
                            id = (args["id"] as? Number)?.toInt() ?: 8151,
                            hour = (args["hour"] as? Number)?.toInt() ?: 8,
                            minute = (args["minute"] as? Number)?.toInt() ?: 0,
                            title = args["title"]?.toString() ?: "أذكار اليوم",
                            body = args["body"]?.toString() ?: "",
                            primaryColor = primaryCol,
                            surfaceColor = templateCol,
                            borderColor = borderCol,
                            textColor = textCol,
                            iconColor = iconCol,
                            fontFamily = args["fontFamily"]?.toString() ?: "Amiri",
                            isCompact = false,
                            style = kind,
                            placement = args["placement"]?.toString() ?: "أعلى الشاشة",
                            sideAlignment = args["sideAlignment"]?.toString() ?: "وسط",
                            shapeIndex = (args["shapeIndex"] as? Number)?.toInt() ?: 0,
                            iconShapeName = args["iconShapeName"]?.toString() ?: "هلال",
                            showOrnaments = args["decoration"] as? Boolean ?: false,
                            allowLater = false,
                            scale = (args["scale"] as? Number)?.toDouble() ?: 0.95,
                            durationSeconds = (args["durationSeconds"] as? Number)?.toInt() ?: 30,
                            overlayType = kind,
                            sectionKey = args["sectionKey"]?.toString() ?: "",
                            audioAsset = args["audioAsset"]?.toString() ?: "",
                            dayOfWeek = (args["dayOfWeek"] as? Number)?.toInt() ?: 0,
                            progressiveHighlight = args["progressiveHighlight"] as? Boolean ?: true
                        )
                        result.success(true)
                    }
                }

                "cancelCircularOverlay" -> {
                    val id = (call.argument<Number>("id")?.toInt() ?: 8151)
                    DhikrOverlayScheduler.cancel(this, id)
                    result.success(true)
                }

                "cancelDailyWirdOverlay" -> {
                    DhikrOverlayScheduler.cancel(this, DhikrOverlayScheduler.WIRD_ID)
                    result.success(true)
                }

                "playDhikrAudio" -> {
                    val args = call.arguments as? Map<*, *>
                    val assetPath = args?.get("assetPath")?.toString().orEmpty()
                    if (assetPath.isBlank()) {
                        result.success(false)
                    } else {
                        val intent = Intent(this, DhikrMediaPlaybackService::class.java).apply {
                            action = DhikrMediaPlaybackService.ACTION_PLAY
                            putExtra("assetPath", assetPath)
                            putExtra("title", args?.get("title")?.toString() ?: "مشغل الأذكار")
                            putExtra("trackId", args?.get("trackId")?.toString() ?: "")
                        }
                        try {
                            ContextCompat.startForegroundService(this, intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("AUDIO_START_ERROR", e.message, null)
                        }
                    }
                }

                "toggleDhikrAudio" -> {
                    val intent = Intent(this, DhikrMediaPlaybackService::class.java).apply {
                        action = DhikrMediaPlaybackService.ACTION_TOGGLE
                    }
                    try {
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("AUDIO_TOGGLE_ERROR", e.message, null)
                    }
                }

                "stopDhikrAudio" -> {
                    val intent = Intent(this, DhikrMediaPlaybackService::class.java).apply {
                        action = DhikrMediaPlaybackService.ACTION_STOP
                    }
                    try { startService(intent) } catch (_: Exception) {}
                    result.success(true)
                }

                "getDhikrAudioProgress" -> {
                    result.success(DhikrMediaPlaybackService.readProgress())
                }

                "seekDhikrAudio" -> {
                    val positionMs = call.argument<Number>("positionMs")?.toInt() ?: 0
                    result.success(DhikrMediaPlaybackService.seekTo(positionMs))
                }

                "didDhikrAudioFail" -> {
                    result.success(DhikrMediaPlaybackService.didLastPlaybackFail())
                }

                "showCompactNotification",
                "showSmallNotification",
                "showPrimaryNotification",
                "showFloatingDhikr",
                "showAdhanOverlay",
                "showFloatingAdhan",
                "showOverlayAlert" -> {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.error(
                            "INVALID_ARGUMENTS",
                            "بيانات الذكر غير صحيحة",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    val enrichedArgs = args.toMutableMap().apply {
                        if (call.method == "showAdhanOverlay" || call.method == "showFloatingAdhan") {
                            put("isAdhan", true)
                        } else {
                            putIfAbsent("isCompact", true)
                            putIfAbsent("style", "compact")
                        }
                    }

                    if (!hasOverlayPermission()) {
                        pendingOverlay = enrichedArgs
                        requestDrawOverlayPermission()
                        result.success(false)
                    } else {
                        dispatchOverlay(enrichedArgs)
                        result.success(true)
                    }
                }

                "hideFloatingDhikr",
                "hideOverlay",
                "stopOverlayService",
                "hideAdhanOverlay",
                "hideFloatingAdhan" -> {
                    hideFloatingService()
                    DhikrOverlayReceiver.hideOverlay()
                    pendingOverlay = null
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            adhanChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playAdhan", "playAdhanAudio" -> {
                    val prayerName =
                        call.argument<String>("prayerName") ?: "الصلاة"
                    val prayerTime =
                        call.argument<String>("prayerTime") ?: ""
                    val volume = (call.argument<Number>("volume")?.toDouble() ?: 0.85)
                        .coerceIn(0.0, 1.0)

                    val intent = Intent(
                        this,
                        AdhanPlaybackService::class.java
                    ).apply {
                        action = AdhanPlaybackService.ACTION_PLAY
                        putExtra(AdhanPlaybackService.EXTRA_PRAYER_NAME, prayerName)
                        putExtra(AdhanPlaybackService.EXTRA_PRAYER_TIME, prayerTime)
                        putExtra("volume", volume)
                    }

                    try {
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("ADHAN_START_ERROR", e.message, null)
                    }
                }

                "stopAdhan", "stopAdhanAudio", "onAdhanDismissed" -> {
                    val intent = Intent(
                        this,
                        AdhanPlaybackService::class.java
                    ).apply {
                        action = AdhanPlaybackService.ACTION_STOP
                    }
                    try { startService(intent) } catch (_: Exception) {}
                    result.success(true)
                }

                "onAdhanTriggered" -> {
                    result.success(true)
                }

                "schedulePrayerTimes" -> {
                    val rawList = call.argument<List<*>>("prayers")
                    if (rawList == null || rawList.size != 5) {
                        result.error(
                            "INVALID_PRAYERS",
                            "يجب إرسال مواقيت الصلوات الخمس",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    try {
                        val prayers = rawList.map { rawItem ->
                            val item = rawItem as? Map<*, *>
                                ?: throw IllegalArgumentException("بيانات صلاة غير صحيحة")
                            val name = item["name"] as? String
                                ?: throw IllegalArgumentException("اسم الصلاة غير موجود")
                            val hour = (item["hour"] as? Number)?.toInt()
                                ?: throw IllegalArgumentException("ساعة الصلاة غير صحيحة")
                            val minute = (item["minute"] as? Number)?.toInt()
                                ?: throw IllegalArgumentException("دقيقة الصلاة غير صحيحة")
                            require(hour in 0..23 && minute in 0..59)
                            AdhanScheduler.Prayer(
                                name = name,
                                hour = hour,
                                minute = minute
                            )
                        }

                        AdhanScheduler.cancelAll(this)
                        AdhanScheduler.scheduleAll(this, prayers)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SCHEDULE_ERROR", e.message, null)
                    }
                }

                "cancelPrayerTimes" -> {
                    AdhanScheduler.cancelAll(this)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
        dispatchOpenSection(intent)
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if ((keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) &&
            AdhanPlaybackService.isPlayingNow
        ) {
            try {
                startService(
                    Intent(this, AdhanPlaybackService::class.java).apply {
                        action = AdhanPlaybackService.ACTION_STOP
                    }
                )
            } catch (_: Exception) {
            }
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    private fun hasOverlayPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            Settings.canDrawOverlays(this)
    }

    private fun canScheduleExactAlarms(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager
        return alarmManager.canScheduleExactAlarms()
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        if (isIgnoringBatteryOptimizations()) return true
        return try {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun requestDrawOverlayPermission() {
        if (
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !Settings.canDrawOverlays(this)
        ) {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
        }
    }

    private fun resolveColorsFromName(colorName: String): IntArray {
        return when (colorName) {
            "زمردي" -> intArrayOf(
                0xFF10B981.toInt(),
                0xFFFFFFFF.toInt(),
                0xFF10B981.toInt(),
                0xFF062E22.toInt()
            )
            "فيروزي" -> intArrayOf(
                0xFF14B8A6.toInt(),
                0xFFFFFFFF.toInt(),
                0xFF2DD4BF.toInt(),
                0xFF0F2926.toInt()
            )
            "كحلي" -> intArrayOf(
                0xFF2563EB.toInt(),
                0xFFFFFFFF.toInt(),
                0xFF3B82F6.toInt(),
                0xFF0F172A.toInt()
            )
            else -> intArrayOf(
                0xFFF59E0B.toInt(),
                0xFFFFFFFF.toInt(),
                0xFFF5B014.toInt(),
                0xFF1E1B12.toInt()
            )
        }
    }

    private fun dispatchOverlay(args: Map<*, *>) {
        if (args["isAdhan"] == true) {
            showFloatingService(args)
        } else {
            showCompactReceiver(args)
        }
    }

    private fun showCompactReceiver(args: Map<*, *>) {
        val colorName = args["colorName"]?.toString() ?: "فيروزي"
        val palette = resolveColorsFromName(colorName)
        val rawScale = (args["sizeScale"] as? Number)?.toFloat()
            ?: (args["scale"] as? Number)?.toFloat()
            ?: 0.72f

        val primaryCol = (args["primaryColor"] as? Number)?.toInt() ?: palette[0]
        val templateCol = (args["templateColor"] as? Number)?.toInt()
            ?: (args["surfaceColor"] as? Number)?.toInt()
            ?: palette[1]
        val borderCol = (args["borderColor"] as? Number)?.toInt() ?: palette[2]
        val textCol = (args["textColor"] as? Number)?.toInt() ?: palette[3]
        val iconCol = (args["iconColor"] as? Number)?.toInt() ?: primaryCol

        val intent = Intent(this, DhikrOverlayReceiver::class.java).apply {
            putExtra("title", args["title"]?.toString() ?: "ذكر الله")
            putExtra("body", args["body"]?.toString() ?: "")
            putExtra("shapeIndex", (args["shapeIndex"] as? Number)?.toInt() ?: 0)
            putExtra("placement", args["placement"]?.toString() ?: "أعلى الشاشة")
            putExtra("sideAlignment", args["sideAlignment"]?.toString() ?: "وسط")
            putExtra("colorName", colorName)
            putExtra("iconShapeName", args["iconShapeName"]?.toString() ?: "هلال")
            putExtra("fontFamily", args["fontFamily"]?.toString() ?: "Amiri")
            putExtra("sizeScale", rawScale)
            putExtra("scale", rawScale.toDouble())
            putExtra(
                "decoration",
                (args["decoration"] as? Boolean)
                    ?: (args["showOrnaments"] as? Boolean)
                    ?: true
            )
            putExtra(
                "progressiveHighlight",
                args["progressiveHighlight"] as? Boolean ?: true
            )
            putExtra(
                "durationSeconds",
                (args["durationSeconds"] as? Number)?.toInt() ?: 12
            )
            putExtra("overlayType", args["overlayType"]?.toString() ?: "compact")
            putExtra("sectionKey", args["sectionKey"]?.toString() ?: "")
            putExtra("audioAsset", args["audioAsset"]?.toString() ?: "")
            putExtra("isWird", args["isWird"] as? Boolean ?: false)
            putExtra("snoozeMinutes", (args["snoozeMinutes"] as? Number)?.toInt() ?: 30)
            putExtra("primaryColor", primaryCol)
            putExtra("surfaceColor", templateCol)
            putExtra("templateColor", templateCol)
            putExtra("borderColor", borderCol)
            putExtra("textColor", textCol)
            putExtra("iconColor", iconCol)
        }

        sendBroadcast(intent)
    }

    private fun showFloatingService(args: Map<*, *>) {
        val colorName = args["colorName"]?.toString() ?: "ذهبي"
        val palette = resolveColorsFromName(colorName)

        val rawScale = (args["sizeScale"] as? Number)?.toDouble()
            ?: (args["scale"] as? Number)?.toDouble()
            ?: 1.0

        val intent = Intent(this, DhikrOverlayService::class.java).apply {
            action = DhikrOverlayService.ACTION_SHOW
            putExtra("isAdhan", args["isAdhan"] as? Boolean ?: false)
            putExtra("title", args["title"]?.toString() ?: "ذكر الله")
            putExtra("body", args["body"]?.toString() ?: "")
            putExtra("shapeIndex", (args["shapeIndex"] as? Number)?.toInt() ?: 0)
            putExtra("placement", args["placement"]?.toString() ?: "أعلى الشاشة")
            putExtra("colorName", colorName)
            putExtra("iconShapeName", args["iconShapeName"]?.toString() ?: "مسجد")
            putExtra("fontFamily", args["fontFamily"]?.toString() ?: "Amiri")
            putExtra("scale", rawScale)
            putExtra(
                "showOrnaments",
                (args["decoration"] as? Boolean)
                    ?: (args["showOrnaments"] as? Boolean)
                    ?: true
            )
            putExtra(
                "primaryColor",
                (args["primaryColor"] as? Number)?.toInt() ?: palette[0]
            )
            putExtra(
                "surfaceColor",
                (args["templateColor"] as? Number)?.toInt()
                    ?: (args["surfaceColor"] as? Number)?.toInt()
                    ?: palette[1]
            )
            putExtra(
                "borderColor",
                (args["borderColor"] as? Number)?.toInt() ?: palette[2]
            )
            putExtra(
                "textColor",
                (args["textColor"] as? Number)?.toInt() ?: palette[3]
            )
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun hideFloatingService() {
        DhikrOverlayService.hideActiveOverlay()
    }

    override fun onResume() {
        super.onResume()
        val overlayPermissionNow = hasOverlayPermission()
        val overlayPermissionBefore = overlayPermissionOnPreviousResume
        overlayPermissionOnPreviousResume = overlayPermissionNow
        val exactAlarmNow = canScheduleExactAlarms()
        val exactAlarmBefore = exactAlarmOnPreviousResume
        exactAlarmOnPreviousResume = exactAlarmNow
        if ((overlayPermissionBefore == false && overlayPermissionNow) ||
            (exactAlarmBefore == false && exactAlarmNow)
        ) {
            overlayMethodChannel?.invokeMethod("overlayPermissionGranted", null)
        }
        if (overlayPermissionNow) {
            pendingOverlay?.let {
                dispatchOverlay(it)
                pendingOverlay = null
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        dispatchOpenSection(intent)
    }

    private fun dispatchOpenSection(source: Intent?) {
        val categoryIndex = source?.getIntExtra("categoryIndex", -1) ?: -1
        if (categoryIndex < 0) return
        pendingCategoryIndex = categoryIndex
        android.os.Handler(mainLooper).postDelayed({
            overlayMethodChannel?.invokeMethod(
                "openAdhkarSection",
                mapOf("categoryIndex" to categoryIndex)
            )
        }, 700L)
    }
}
