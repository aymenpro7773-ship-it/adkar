package com.example.muslim_adhkar

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

class DhikrMediaActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_MEDIA_BACK = "com.example.muslim_adhkar.MEDIA_ACTION_BACK"
        const val ACTION_MEDIA_TOGGLE = "com.example.muslim_adhkar.MEDIA_ACTION_TOGGLE"
        const val ACTION_MEDIA_FORWARD = "com.example.muslim_adhkar.MEDIA_ACTION_FORWARD"
        const val ACTION_MEDIA_STOP = "com.example.muslim_adhkar.MEDIA_ACTION_STOP"
        const val ACTION_MEDIA_HIDE = "com.example.muslim_adhkar.MEDIA_ACTION_HIDE"
        const val ACTION_STOP_ADHAN = "com.example.muslim_adhkar.ACTION_STOP_ADHAN_BROADCAST"
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_MEDIA_BACK -> {
                if (!DhikrMediaPlaybackService.handleActionFromReceiver(DhikrMediaPlaybackService.ACTION_BACK)) {
                    dispatchServiceAction(context, DhikrMediaPlaybackService::class.java, DhikrMediaPlaybackService.ACTION_BACK)
                }
            }
            ACTION_MEDIA_TOGGLE -> {
                if (!DhikrMediaPlaybackService.handleActionFromReceiver(DhikrMediaPlaybackService.ACTION_TOGGLE)) {
                    dispatchServiceAction(context, DhikrMediaPlaybackService::class.java, DhikrMediaPlaybackService.ACTION_TOGGLE)
                }
            }
            ACTION_MEDIA_FORWARD -> {
                if (!DhikrMediaPlaybackService.handleActionFromReceiver(DhikrMediaPlaybackService.ACTION_FORWARD)) {
                    dispatchServiceAction(context, DhikrMediaPlaybackService::class.java, DhikrMediaPlaybackService.ACTION_FORWARD)
                }
            }
            ACTION_MEDIA_HIDE -> {
                if (!DhikrMediaPlaybackService.handleActionFromReceiver(DhikrMediaPlaybackService.ACTION_HIDE_NOTIFICATION)) {
                    try {
                        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                            .cancel(7310)
                    } catch (_: Exception) {
                    }
                }
            }
            ACTION_MEDIA_STOP -> {
                if (!DhikrMediaPlaybackService.handleActionFromReceiver(DhikrMediaPlaybackService.ACTION_STOP)) {
                    try {
                        context.stopService(Intent(context, DhikrMediaPlaybackService::class.java))
                    } catch (_: Exception) {
                    }
                    try {
                        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                            .cancel(7310)
                    } catch (_: Exception) {
                    }
                }
            }
            ACTION_STOP_ADHAN -> {
                if (!AdhanPlaybackService.stopActiveInstance()) {
                    try {
                        context.stopService(Intent(context, AdhanPlaybackService::class.java))
                    } catch (_: Exception) {
                    }
                }
                try {
                    (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).apply {
                        cancel(7301)
                        cancel(7302)
                    }
                } catch (_: Exception) {
                }
                try {
                    DhikrOverlayService.hideActiveOverlay()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun dispatchServiceAction(context: Context, cls: Class<*>, actionName: String) {
        val svcIntent = Intent(context, cls).apply { action = actionName }
        try {
            ContextCompat.startForegroundService(context, svcIntent)
        } catch (_: Exception) {
            try {
                context.startService(svcIntent)
            } catch (_: Exception) {
            }
        }
    }
}
