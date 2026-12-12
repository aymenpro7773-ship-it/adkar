package com.example.muslim_adhkar

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.content.res.AssetFileDescriptor
import android.database.ContentObserver
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.widget.Toast
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector

class AdhanPlaybackService : Service() {

    companion object {
        const val ACTION_PLAY = "com.example.muslim_adhkar.PLAY_ADHAN"
        const val ACTION_STOP = "com.example.muslim_adhkar.STOP_ADHAN"

        const val EXTRA_PRAYER_NAME = "prayer_name"
        const val EXTRA_PRAYER_TIME = "prayer_time"
        const val EXTRA_VOLUME = "volume"

        private const val CHANNEL_ID = "adhan_playback_channel"
        private const val DUA_CHANNEL_ID = "adhan_post_dua_channel"
        private const val NOTIFICATION_ID = 7301
        private const val DUA_NOTIFICATION_ID = 7309
        private const val DUPLICATE_GUARD_MS = 120_000L
        private const val TEST_GUARD_MS = 3000L
        private const val VOLUMES_PREF_PREFIX = "flutter.azkari_adhan_volumes_v1_"
        private const val LAST_SLOT_KEY = "flutter.azkari_last_adhan_slot_v1"
        private const val LAST_TIME_MS_KEY = "flutter.azkari_last_adhan_time_ms_v1"

        @Volatile
        var isPlayingNow: Boolean = false
            private set

        @Volatile
        private var activeInstance: AdhanPlaybackService? = null

        fun stopActiveInstance(): Boolean {
            val inst = activeInstance ?: return false
            inst.mainHandler.post {
                inst.stopAdhan(showPostDua = true)
            }
            return true
        }

        @Synchronized
        fun claimPrayerSlotIfFresh(
            context: Context,
            prayerName: String,
            prayerTime: String
        ): Boolean {
            val cleanName = prayerName.trim()
            val cleanTime = prayerTime.trim()
            val slotKey = "$cleanName|$cleanTime"
            val nowMs = System.currentTimeMillis()
            return try {
                val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val lastKey = prefs.getString(LAST_SLOT_KEY, null)
                val lastMs = prefs.getLong(LAST_TIME_MS_KEY, 0L)
                val samePrayerRecent = lastKey != null &&
                    lastKey.startsWith("$cleanName|") &&
                    (nowMs - lastMs) in 0L until DUPLICATE_GUARD_MS
                if ((cleanTime.isNotEmpty() && lastKey == slotKey && (nowMs - lastMs) in 0L until DUPLICATE_GUARD_MS) ||
                    samePrayerRecent
                ) {
                    false
                } else {
                    prefs.edit()
                        .putString(LAST_SLOT_KEY, slotKey)
                        .putLong(LAST_TIME_MS_KEY, nowMs)
                        .commit()
                    true
                }
            } catch (_: Exception) {
                true
            }
        }
    }

    private var mediaPlayer: MediaPlayer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var lastStartElapsedMs: Long = -10_000L
    private var lastStartedPrayer: String = ""
    private var volumeObserver: ContentObserver? = null
    private var initialAlarmVol = -1
    private var initialMusicVol = -1
    private var initialRingVol = -1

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
        when (intent?.action) {
            ACTION_STOP -> {
                stopAdhan(showPostDua = true)
                return START_NOT_STICKY
            }

            ACTION_PLAY -> {
                val prayerName =
                    intent.getStringExtra(EXTRA_PRAYER_NAME) ?: "الصلاة"
                val prayerTime =
                    intent.getStringExtra(EXTRA_PRAYER_TIME) ?: ""
                val extraVol = if (intent.hasExtra(EXTRA_VOLUME)) {
                    intent.getDoubleExtra(EXTRA_VOLUME, -1.0)
                } else {
                    -1.0
                }
                val resolvedVolume = resolveAdhanVolume(prayerName, extraVol)
                startAdhan(prayerName, prayerTime, resolvedVolume)
            }
        }
        return START_NOT_STICKY
    }

    private fun resolveAdhanVolume(prayerName: String, extraVol: Double): Float {
        if (extraVol in 0.0..1.0) {
            return extraVol.toFloat()
        }
        try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val key = "$VOLUMES_PREF_PREFIX$prayerName"
            val raw = prefs.all[key]
            val saved = when (raw) {
                is Double -> raw
                is Float -> raw.toDouble()
                is Number -> raw.toDouble()
                is String -> raw.toDoubleOrNull()
                else -> null
            }
            if (saved != null && saved in 0.0..1.0) {
                return saved.toFloat()
            }
        } catch (_: Exception) {
        }
        return 0.85f
    }

    private fun openAdhanAssetDescriptor(): AssetFileDescriptor? {
        val loader = FlutterInjector.instance().flutterLoader()
        val candidates = listOf(
            loader.getLookupKeyForAsset("assets/audio/adhan_call.mp3"),
            "flutter_assets/assets/audio/adhan_call.mp3",
            "assets/audio/adhan_call.mp3"
        )
        for (path in candidates) {
            try {
                return assets.openFd(path)
            } catch (_: Exception) {
            }
        }
        return null
    }

    private fun registerVolumeButtonObserver() {
        unregisterVolumeButtonObserver()
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            initialAlarmVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
            initialMusicVol = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
            initialRingVol = audioManager.getStreamVolume(AudioManager.STREAM_RING)

            val observer = object : ContentObserver(mainHandler) {
                override fun onChange(selfChange: Boolean) {
                    super.onChange(selfChange)
                    if (!isPlayingNow) return
                    try {
                        val curAlarm = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
                        val curMusic = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        val curRing = audioManager.getStreamVolume(AudioManager.STREAM_RING)
                        if (curAlarm != initialAlarmVol || curMusic != initialMusicVol || curRing != initialRingVol) {
                            stopAdhan(showPostDua = true)
                        }
                    } catch (_: Exception) {
                    }
                }
            }
            contentResolver.registerContentObserver(Settings.System.CONTENT_URI, true, observer)
            volumeObserver = observer
        } catch (_: Exception) {
        }
    }

    private fun unregisterVolumeButtonObserver() {
        val obs = volumeObserver ?: return
        try {
            contentResolver.unregisterContentObserver(obs)
        } catch (_: Exception) {
        }
        volumeObserver = null
    }

    private fun startAdhan(
        prayerName: String,
        prayerTime: String,
        volume: Float
    ) {
        val nowElapsed = SystemClock.elapsedRealtime()
        val guardWindow = if (prayerTime.isNotBlank()) DUPLICATE_GUARD_MS else TEST_GUARD_MS
        if (
            mediaPlayer?.isPlaying == true &&
            prayerName == lastStartedPrayer &&
            (nowElapsed - lastStartElapsedMs) < guardWindow
        ) {
            return
        }
        lastStartElapsedMs = nowElapsed
        lastStartedPrayer = prayerName

        createNotificationChannel()
        val notification = createNotification(prayerName, prayerTime)

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(
                    NOTIFICATION_ID,
                    notification
                )
            }
        } catch (_: Exception) {
            try {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(NOTIFICATION_ID, notification)
            } catch (_: Exception) {
            }
        }

        stopPlayer()

        val descriptor = openAdhanAssetDescriptor()
        if (descriptor == null) {
            mainHandler.post {
                Toast.makeText(
                    applicationContext,
                    "تعذر العثور على ملف صوت الأذان (assets/audio/adhan_call.mp3)",
                    Toast.LENGTH_SHORT
                ).show()
            }
            stopAdhan(showPostDua = false)
            return
        }

        val safeVol = volume.coerceIn(0.0f, 1.0f)

        try {
            mediaPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(
                    descriptor.fileDescriptor,
                    descriptor.startOffset,
                    descriptor.length
                )
                setVolume(safeVol, safeVol)
                setOnCompletionListener {
                    stopAdhan(showPostDua = true)
                }
                setOnErrorListener { _, _, _ ->
                    stopAdhan(showPostDua = false)
                    true
                }
                prepare()
                setVolume(safeVol, safeVol)
                if (safeVol > 0.0f) {
                    isPlayingNow = true
                    registerVolumeButtonObserver()
                    start()
                } else {
                    stopAdhan(showPostDua = false)
                }
            }
        } catch (_: Exception) {
            stopAdhan(showPostDua = false)
        } finally {
            try {
                descriptor.close()
            } catch (_: Exception) {
            }
        }
    }

    private fun createNotification(
        prayerName: String,
        prayerTime: String
    ): Notification {
        val stopIntent = Intent(this, DhikrMediaActionReceiver::class.java).apply {
            action = DhikrMediaActionReceiver.ACTION_STOP_ADHAN
        }

        val stopPendingIntent = PendingIntent.getBroadcast(
            this,
            7302,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val openIntent = packageManager.getLaunchIntentForPackage(packageName)
        val openPendingIntent = openIntent?.let {
            PendingIntent.getActivity(
                this,
                7303,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("حان الآن موعد أذان $prayerName")
            .setContentText(
                if (prayerTime.isNotEmpty()) "وقت الصلاة: $prayerTime — اضغط إيقاف الأذان أو زر الصوت للإيقاف"
                else "حان وقت الصلاة — اضغط إيقاف الأذان أو زر الصوت للإيقاف"
            )
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .addAction(
                android.R.drawable.ic_media_pause,
                "إيقاف الأذان",
                stopPendingIntent
            )
            .apply {
                if (openPendingIntent != null) {
                    setContentIntent(openPendingIntent)
                }
            }
            .build()
    }

    private fun showPostAdhanDuaNotification() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        try {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        DUA_CHANNEL_ID,
                        "دعاء ما بعد الأذان",
                        NotificationManager.IMPORTANCE_DEFAULT
                    )
                )
            }
            val duaText =
                "اللهم رب هذه الدعوة التامة والصلاة القائمة آت محمداً الوسيلة والفضيلة وابعثه مقاماً محموداً الذي وعدته"
            val openIntent = packageManager.getLaunchIntentForPackage(packageName)?.let {
                PendingIntent.getActivity(
                    this,
                    7319,
                    it,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            }
            val notif = NotificationCompat.Builder(this, DUA_CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("دعاء بعد الأذان")
                .setContentText(duaText)
                .setStyle(NotificationCompat.BigTextStyle().bigText(duaText))
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setAutoCancel(true)
                .apply { if (openIntent != null) setContentIntent(openIntent) }
                .build()
            manager.notify(DUA_NOTIFICATION_ID, notif)
        } catch (_: Exception) {
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "أذان الصلاة",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "إشعار تشغيل الأذان"
                setSound(null, null)
                enableVibration(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }

            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(channel)
        }
    }

    private fun stopPlayer() {
        isPlayingNow = false
        unregisterVolumeButtonObserver()
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    private fun stopAdhan(showPostDua: Boolean = true) {
        val wasActive = isPlayingNow || mediaPlayer != null
        lastStartedPrayer = ""
        stopPlayer()
        try {
            DhikrOverlayService.hideActiveOverlay()
        } catch (_: Exception) {
        }
        try {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            manager.cancel(NOTIFICATION_ID)
        } catch (_: Exception) {
        }
        if (showPostDua && wasActive) {
            showPostAdhanDuaNotification()
        }
        try {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        stopPlayer()
        if (activeInstance === this) activeInstance = null
        super.onDestroy()
    }
}
