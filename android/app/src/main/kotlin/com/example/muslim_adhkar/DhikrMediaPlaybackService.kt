package com.example.muslim_adhkar

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.content.res.AssetFileDescriptor
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.media.app.NotificationCompat.MediaStyle
import io.flutter.FlutterInjector
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.atomic.AtomicInteger

class DhikrMediaPlaybackService : Service() {
    companion object {
        const val ACTION_PLAY = "com.example.muslim_adhkar.DHIKR_PLAY"
        const val ACTION_TOGGLE = "com.example.muslim_adhkar.DHIKR_TOGGLE"
        const val ACTION_STOP = "com.example.muslim_adhkar.DHIKR_STOP"
        const val ACTION_BACK = "com.example.muslim_adhkar.DHIKR_BACK"
        const val ACTION_FORWARD = "com.example.muslim_adhkar.DHIKR_FORWARD"
        const val ACTION_HIDE_NOTIFICATION = "com.example.muslim_adhkar.DHIKR_HIDE_NOTIFICATION"

        private const val CHANNEL_ID = "dhikr_media_playback_v2"
        private const val NOTIFICATION_ID = 7310
        private const val SEEK_MS = 15_000

        @Volatile
        private var activeService: DhikrMediaPlaybackService? = null

        @Volatile
        private var lastPlaybackFailed = false

        fun handleActionFromReceiver(action: String): Boolean {
            val svc = activeService ?: return false
            svc.handler.post {
                svc.dispatchAction(action, null)
            }
            return true
        }

        fun readProgress(): Map<String, Int>? {
            val svc = activeService ?: return null
            return svc.progressSnapshot()
        }

        fun didLastPlaybackFail(): Boolean = lastPlaybackFailed

        fun seekTo(positionMs: Int): Boolean = activeService?.seekToPosition(positionMs) ?: false
    }

    private var player: MediaPlayer? = null
    private var activeDescriptor: AssetFileDescriptor? = null
    private var mediaSession: MediaSessionCompat? = null
    private var focusRequest: AudioFocusRequest? = null
    private var title = "مشغل الأذكار"
    private var assetPath = ""

    private val playbackGeneration = AtomicInteger(0)

    @Volatile
    private var isPreparing = false

    @Volatile
    private var isNotificationHidden = false

    private val handler = Handler(Looper.getMainLooper())
    private val progressTask = object : Runnable {
        override fun run() {
            updateMediaSessionState()
            if (player != null || isPreparing) {
                handler.postDelayed(this, 1000L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        activeService = this
        initMediaSession()
    }

    private fun initMediaSession() {
        try {
            mediaSession?.release()
            val session = MediaSessionCompat(this, "AzkariMediaSession")
            session.setCallback(
                object : MediaSessionCompat.Callback() {
                    override fun onPlay() {
                        val p = player ?: return
                        if (!isPreparing && !p.isPlaying) {
                            try {
                                requestAudioFocus()
                                p.start()
                                updateMediaSessionState()
                                if (!isNotificationHidden) updateNotification()
                            } catch (_: Exception) {
                            }
                        }
                    }

                    override fun onPause() {
                        val p = player ?: return
                        if (!isPreparing && p.isPlaying) {
                            try {
                                p.pause()
                                updateMediaSessionState()
                                if (!isNotificationHidden) updateNotification()
                            } catch (_: Exception) {
                            }
                        }
                    }

                    override fun onSeekTo(pos: Long) {
                        seekToPosition(pos.toInt())
                    }

                    override fun onRewind() {
                        seekBy(-SEEK_MS)
                    }

                    override fun onFastForward() {
                        seekBy(SEEK_MS)
                    }

                    override fun onStop() {
                        stopPlayback()
                    }
                },
                handler
            )
            session.isActive = true
            mediaSession = session
        } catch (_: Exception) {
        }
    }

    private fun requestAudioFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .build()
                focusRequest = req
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
            }
        } catch (_: Exception) {
        }
    }

    private fun abandonAudioFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
                focusRequest = null
            }
        } catch (_: Exception) {
        }
    }

    private fun progressSnapshot(): Map<String, Int>? {
        if (isPreparing) {
            return mapOf(
                "positionMs" to 0,
                "durationMs" to 0,
                "isPlaying" to 1,
                "isBuffering" to 1
            )
        }
        val current = player ?: return null
        return try {
            mapOf(
                "positionMs" to current.currentPosition.coerceAtLeast(0),
                "durationMs" to current.duration.coerceAtLeast(0),
                "isPlaying" to if (current.isPlaying) 1 else 0,
                "isBuffering" to 0
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun seekToPosition(positionMs: Int): Boolean {
        if (isPreparing) return false
        val current = player ?: return false
        return try {
            val dur = current.duration.coerceAtLeast(0)
            if (dur <= 0) return false
            current.seekTo(positionMs.coerceIn(0, dur))
            updateMediaSessionState()
            if (!isNotificationHidden) updateNotification()
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        dispatchAction(intent?.action, intent)
        return START_NOT_STICKY
    }

    private fun dispatchAction(action: String?, intent: Intent?) {
        when (action) {
            ACTION_PLAY -> {
                title = intent?.getStringExtra("title")?.takeIf { it.isNotBlank() } ?: "مشغل الأذكار"
                assetPath = intent?.getStringExtra("assetPath") ?: ""
                isNotificationHidden = false
                lastPlaybackFailed = false
                startPlayback()
            }
            ACTION_TOGGLE -> togglePlayback()
            ACTION_BACK -> seekBy(-SEEK_MS)
            ACTION_FORWARD -> seekBy(SEEK_MS)
            ACTION_HIDE_NOTIFICATION -> hideNotificationKeepPlayback()
            ACTION_STOP -> stopPlayback()
        }
    }

    private fun startPlayback() {
        val gen = playbackGeneration.incrementAndGet()

        if (assetPath.isBlank()) {
            stopPlayback()
            return
        }

        createChannel()
        releasePlayer()
        if (mediaSession == null) initMediaSession()
        mediaSession?.isActive = true

        isNotificationHidden = false
        isPreparing = true
        lastPlaybackFailed = false
        updateMediaSessionState()

        val initial = buildNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    initial,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, initial)
            }
        } catch (_: Exception) {
            try {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                    .notify(NOTIFICATION_ID, initial)
            } catch (_: Exception) {
            }
        }

        handler.removeCallbacks(progressTask)
        handler.post(progressTask)

        val trimmed = assetPath.trim()
        if (trimmed.startsWith("http://", ignoreCase = true) ||
            trimmed.startsWith("https://", ignoreCase = true)
        ) {
            Thread {
                val resolvedUrl = resolveFinalHttpUrl(trimmed)
                if (playbackGeneration.get() != gen) return@Thread
                handler.post {
                    if (playbackGeneration.get() != gen) return@post
                    prepareMediaPlayerWithUrl(resolvedUrl, gen)
                }
            }.start()
        } else {
            prepareMediaPlayerWithAsset(trimmed, gen)
        }
    }

    private fun resolveFinalHttpUrl(initialUrl: String): String {
        var currentUrl = initialUrl
        for (hop in 0 until 8) {
            var conn: HttpURLConnection? = null
            try {
                conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
                    requestMethod = "GET"
                    setRequestProperty("Range", "bytes=0-1")
                    connectTimeout = 10_000
                    readTimeout = 10_000
                    setRequestProperty(
                        "User-Agent",
                        "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Azkari/1.0"
                    )
                }
                val code = conn.responseCode
                if (code in 300..399) {
                    val location = conn.getHeaderField("Location") ?: break
                    currentUrl = URL(URL(currentUrl), location).toString()
                    continue
                }
                return currentUrl
            } catch (_: Exception) {
                return currentUrl
            } finally {
                try {
                    conn?.disconnect()
                } catch (_: Exception) {
                }
            }
        }
        return currentUrl
    }

    private fun prepareMediaPlayerWithUrl(targetUrl: String, gen: Int) {
        if (playbackGeneration.get() != gen) return
        try {
            val mp = MediaPlayer()
            player = mp
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            val headers = hashMapOf(
                "User-Agent" to "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Azkari/1.0"
            )
            mp.setDataSource(this, android.net.Uri.parse(targetUrl), headers)
            attachCommonPlayerListeners(mp, gen)
            mp.prepareAsync()
        } catch (_: Exception) {
            if (playbackGeneration.get() == gen) {
                lastPlaybackFailed = true
                stopPlayback()
            }
        }
    }

    private fun prepareMediaPlayerWithAsset(rawAssetPath: String, gen: Int) {
        if (playbackGeneration.get() != gen) return
        try {
            val cleanAsset = rawAssetPath.removePrefix("assets/").trim()
            val loader = FlutterInjector.instance().flutterLoader()
            val candidates = listOf(
                loader.getLookupKeyForAsset("assets/$cleanAsset"),
                "flutter_assets/assets/$cleanAsset",
                "assets/$cleanAsset"
            )
            var descriptor: AssetFileDescriptor? = null
            for (cand in candidates) {
                try {
                    descriptor = assets.openFd(cand)
                    break
                } catch (_: Exception) {
                }
            }
            if (descriptor == null) {
                lastPlaybackFailed = true
                stopPlayback()
                return
            }
            activeDescriptor = descriptor
            val mp = MediaPlayer()
            player = mp
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            mp.setDataSource(
                descriptor.fileDescriptor,
                descriptor.startOffset,
                descriptor.length
            )
            attachCommonPlayerListeners(mp, gen)
            mp.prepareAsync()
        } catch (_: Exception) {
            if (playbackGeneration.get() == gen) {
                lastPlaybackFailed = true
                closeActiveDescriptor()
                stopPlayback()
            }
        }
    }

    private fun attachCommonPlayerListeners(mp: MediaPlayer, gen: Int) {
        mp.setOnPreparedListener { prepared ->
            if (playbackGeneration.get() != gen || player !== prepared) {
                try {
                    prepared.reset()
                    prepared.release()
                } catch (_: Exception) {
                }
                return@setOnPreparedListener
            }
            isPreparing = false
            lastPlaybackFailed = false
            closeActiveDescriptor()
            requestAudioFocus()
            prepared.start()
            updateMediaSessionState()
            if (!isNotificationHidden) updateNotification()
            handler.removeCallbacks(progressTask)
            handler.post(progressTask)
        }
        mp.setOnCompletionListener { completed ->
            if (playbackGeneration.get() == gen && player === completed) {
                stopPlayback()
            }
        }
        mp.setOnErrorListener { errored, _, _ ->
            if (playbackGeneration.get() == gen && player === errored) {
                isPreparing = false
                lastPlaybackFailed = true
                closeActiveDescriptor()
                stopPlayback()
            }
            true
        }
    }

    private fun togglePlayback() {
        if (isPreparing) return
        val current = player ?: return
        try {
            if (current.isPlaying) {
                current.pause()
            } else {
                requestAudioFocus()
                current.start()
            }
            updateMediaSessionState()
            if (!isNotificationHidden) updateNotification()
        } catch (_: Exception) {
        }
    }

    private fun seekBy(deltaMs: Int) {
        if (isPreparing) return
        val current = player ?: return
        try {
            val duration = current.duration.coerceAtLeast(0)
            if (duration <= 0) return
            val target = (current.currentPosition + deltaMs).coerceIn(0, duration)
            current.seekTo(target)
            updateMediaSessionState()
            if (!isNotificationHidden) updateNotification()
        } catch (_: Exception) {
        }
    }

    private fun formatMs(ms: Int): String {
        val totalSec = (ms.coerceAtLeast(0) / 1000)
        val min = totalSec / 60
        val sec = totalSec % 60
        return String.format("%02d:%02d", min, sec)
    }

    private fun updateMediaSessionState() {
        val session = mediaSession ?: return
        val p = player
        val dur = if (isPreparing) 0L else try {
            p?.duration?.toLong()?.coerceAtLeast(0L) ?: 0L
        } catch (_: Exception) {
            0L
        }
        val pos = if (isPreparing) 0L else try {
            p?.currentPosition?.toLong()?.coerceAtLeast(0L) ?: 0L
        } catch (_: Exception) {
            0L
        }
        val stateCode = when {
            isPreparing -> PlaybackStateCompat.STATE_BUFFERING
            p == null -> PlaybackStateCompat.STATE_STOPPED
            try { p.isPlaying } catch (_: Exception) { false } -> PlaybackStateCompat.STATE_PLAYING
            else -> PlaybackStateCompat.STATE_PAUSED
        }

        try {
            session.setMetadata(
                MediaMetadataCompat.Builder()
                    .putString(MediaMetadataCompat.METADATA_KEY_TITLE, title)
                    .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, "أذكاري")
                    .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, dur)
                    .build()
            )
            session.setPlaybackState(
                PlaybackStateCompat.Builder()
                    .setActions(
                        PlaybackStateCompat.ACTION_PLAY or
                            PlaybackStateCompat.ACTION_PAUSE or
                            PlaybackStateCompat.ACTION_PLAY_PAUSE or
                            PlaybackStateCompat.ACTION_SEEK_TO or
                            PlaybackStateCompat.ACTION_REWIND or
                            PlaybackStateCompat.ACTION_FAST_FORWARD or
                            PlaybackStateCompat.ACTION_STOP
                    )
                    .setState(
                        stateCode,
                        pos,
                        if (stateCode == PlaybackStateCompat.STATE_PLAYING) 1.0f else 0.0f
                    )
                    .build()
            )
        } catch (_: Exception) {
        }
    }

    private fun buildNotification(): Notification {
        val playing = try {
            isPreparing || player?.isPlaying == true
        } catch (_: Exception) {
            false
        }
        val duration = if (isPreparing) 0 else try {
            player?.duration?.coerceAtLeast(0) ?: 0
        } catch (_: Exception) {
            0
        }
        val position = if (isPreparing) 0 else try {
            player?.currentPosition?.coerceAtLeast(0) ?: 0
        } catch (_: Exception) {
            0
        }

        val timeText = if (duration > 0) "${formatMs(position)} / ${formatMs(duration)}" else "جاري التحضير..."
        val statusText = "${if (isPreparing) "جاري التحضير" else if (playing) "يعمل الآن" else "متوقف مؤقتاً"} • $timeText"

        val toggleIntent = broadcastIntent(DhikrMediaActionReceiver.ACTION_MEDIA_TOGGLE, 7312)
        val backIntent = broadcastIntent(DhikrMediaActionReceiver.ACTION_MEDIA_BACK, 7311)
        val forwardIntent = broadcastIntent(DhikrMediaActionReceiver.ACTION_MEDIA_FORWARD, 7313)
        val stopIntent = broadcastIntent(DhikrMediaActionReceiver.ACTION_MEDIA_STOP, 7314)
        val hideIntent = broadcastIntent(DhikrMediaActionReceiver.ACTION_MEDIA_HIDE, 7316)

        val openIntent = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(
                this,
                7315,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(statusText)
            .setSubText(timeText)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(false)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setDeleteIntent(hideIntent)
            .addAction(android.R.drawable.ic_media_rew, "-15 ث", backIntent)
            .addAction(
                if (playing) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play,
                if (playing) "إيقاف مؤقت" else "استئناف",
                toggleIntent
            )
            .addAction(android.R.drawable.ic_media_ff, "+15 ث", forwardIntent)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "إخفاء", hideIntent)
            .addAction(android.R.drawable.ic_delete, "إيقاف", stopIntent)

        mediaSession?.sessionToken?.let { token ->
            builder.setStyle(
                MediaStyle()
                    .setMediaSession(token)
                    .setShowActionsInCompactView(0, 1, 2)
            )
        }

        if (openIntent != null) {
            builder.setContentIntent(openIntent)
        }

        return builder.build()
    }

    private fun broadcastIntent(actionName: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, DhikrMediaActionReceiver::class.java).apply {
            action = actionName
        }
        return PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun updateNotification() {
        if (isNotificationHidden) return
        try {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: Exception) {
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "مشغل الأذكار",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "التحكم بتشغيل الأذكار في الخلفية"
                    setSound(null, null)
                    enableVibration(false)
                }
            )
        }
    }

    private fun closeActiveDescriptor() {
        try {
            activeDescriptor?.close()
        } catch (_: Exception) {
        }
        activeDescriptor = null
    }

    private fun releasePlayer() {
        handler.removeCallbacks(progressTask)
        val wasPreparing = isPreparing
        isPreparing = false
        try {
            player?.let { p ->
                if (!wasPreparing) {
                    try {
                        if (p.isPlaying) p.stop()
                    } catch (_: Exception) {
                    }
                }
                try {
                    p.reset()
                } catch (_: Exception) {
                }
                p.release()
            }
        } catch (_: Exception) {
        }
        player = null
        closeActiveDescriptor()
    }

    private fun stopPlayback() {
        playbackGeneration.incrementAndGet()
        isNotificationHidden = true
        releasePlayer()
        abandonAudioFocus()
        isPreparing = false
        updateMediaSessionState()
        try {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTIFICATION_ID)
        } catch (_: Exception) {
        }
        try {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {
        }
        stopSelf()
    }

    private fun hideNotificationKeepPlayback() {
        isNotificationHidden = true
        handler.removeCallbacks(progressTask)
        try {
            mediaSession?.isActive = false
        } catch (_: Exception) {
        }
        try {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_DETACH)
        } catch (_: Exception) {
        }
        try {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                .cancel(NOTIFICATION_ID)
        } catch (_: Exception) {
        }
    }

    override fun onDestroy() {
        releasePlayer()
        abandonAudioFocus()
        try {
            mediaSession?.isActive = false
            mediaSession?.release()
        } catch (_: Exception) {
        }
        mediaSession = null
        if (activeService === this) activeService = null
        super.onDestroy()
    }
}
