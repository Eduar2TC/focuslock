package com.focuslock.app.notifications

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.focuslock.app.MainActivity
import com.focuslock.app.accessibility.FocusAccessibilityService
import com.focuslock.app.blocking.BlockingState
import com.focuslock.app.blocking.BlockingStateStore

class FocusForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "focuslock_channel"
        const val CHANNEL_ID_ALERT = "focuslock_alert_channel"
        // Variants: on API 26+ the channel owns sound and vibration, so the
        // two user preferences (sound, vibration) need one channel each.
        const val CHANNEL_ID_ALERT_SOUND = "focuslock_alert_channel_sound"
        const val CHANNEL_ID_ALERT_VIBRATION = "focuslock_alert_channel_vibration"
        const val CHANNEL_ID_ALERT_SILENT = "focuslock_alert_channel_silent"

        /** Channel that matches the user preferences (REQ-BLK-28). */
        internal fun alertChannelId(soundEnabled: Boolean, vibrationEnabled: Boolean): String =
            when {
                soundEnabled && vibrationEnabled -> CHANNEL_ID_ALERT
                soundEnabled -> CHANNEL_ID_ALERT_SOUND
                vibrationEnabled -> CHANNEL_ID_ALERT_VIBRATION
                else -> CHANNEL_ID_ALERT_SILENT
            }

        /** Creates the four alert channels; safe to call repeatedly. */
        internal fun ensureAlertChannels(manager: NotificationManager) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val sound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()

            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID_ALERT, "Focus Alerts", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Alerts when focus cycles or sessions complete"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 300, 200, 300)
                    setSound(sound, audioAttributes)
                }
            )
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID_ALERT_SOUND, "Focus Alerts (sound)", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Alerts with sound only"
                    enableVibration(false)
                    setSound(sound, audioAttributes)
                }
            )
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID_ALERT_VIBRATION, "Focus Alerts (vibration)", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Alerts with vibration only"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 300, 200, 300)
                    setSound(null, null)
                }
            )
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL_ID_ALERT_SILENT, "Focus Alerts (silent)", NotificationManager.IMPORTANCE_HIGH).apply {
                    description = "Alerts with sound and vibration turned off in settings"
                    enableVibration(false)
                    setSound(null, null)
                }
            )
        }
        const val NOTIFICATION_ID = 1
        const val NOTIFICATION_ID_ALERT = 2

        /** Live instance while the service exists; used by instrumented tests. */
        @Volatile
        internal var currentInstanceForTest: FocusForegroundService? = null

        /**
         * Copy for the foreground notification. On a START_STICKY restart
         * ([isRestart] true, null intent) it falls back to the persisted copy
         * and recomputes the minutes from the persisted phase end
         * (REQ-BLK-03 / REQ-BLK-32). Shared with instrumented tests.
         */
        internal fun resolveStartContent(
            intentTitle: String?,
            intentBody: String?,
            persisted: BlockingState?,
            isRestart: Boolean,
        ): Pair<String, String> {
            val title = intentTitle ?: persisted?.notificationTitle ?: "FocusLock"
            val rawBody = intentBody
                ?: persisted?.notificationBody
                ?: "Focus session active"
            val body = if (isRestart) {
                recomputeRemaining(rawBody, persisted?.phaseEndAtMs)
            } else {
                rawBody
            }
            return title to body
        }

        /**
         * Replaces the trailing "N minutos restantes" with the minutes left
         * until [phaseEndAtMs]. Returns the original body when there is
         * nothing to recompute (no end timestamp, or the phase already ended).
         */
        internal fun recomputeRemaining(body: String, phaseEndAtMs: Long?): String {
            if (phaseEndAtMs == null) return body
            val remainingMs = phaseEndAtMs - System.currentTimeMillis()
            if (remainingMs <= 0L) return body
            val minutes = ((remainingMs + 59_999L) / 60_000L).toInt()
            val match = Regex("^(.*?)(\\d+)(\\s*(?:minutos?|minutes?)\\s+restantes|\\s*remaining)\\s*$")
                .find(body) ?: return body
            val prefix = match.groupValues[1]
            val suffix = match.groupValues[3]
            return "$prefix$minutes$suffix"
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        currentInstanceForTest = this
        createNotificationChannel()
        createAlertNotificationChannel()
    }

    override fun onDestroy() {
        if (currentInstanceForTest === this) currentInstanceForTest = null
        super.onDestroy()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val persisted = BlockingStateStore.read(this)
        val isRestart = intent == null
        // On a START_STICKY restart the persisted copy carries the minutes
        // from the moment it was written. Recompute them from the phase end
        // so the notification does not lie after a kill (REQ-BLK-32).
        val (title, body) = resolveStartContent(
            intent?.getStringExtra("title"),
            intent?.getStringExtra("body"),
            persisted,
            isRestart,
        )

        val notification = createNotification(title, body)
        startForeground(NOTIFICATION_ID, notification)

        // START_STICKY restarts with a null intent after a process kill. In
        // that case re-arm blocking from the persisted state so the session
        // does not silently continue unblocked (ADR-001).
        if (isRestart && persisted != null && persisted.armed) {
            FocusAccessibilityService.restoreFromStore(this)
        }

        return START_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Focus Sessions",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "FocusLock session notifications"
                setShowBadge(false)
            }

            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun createAlertNotificationChannel() {
        ensureAlertChannels(getSystemService(NotificationManager::class.java))
    }

    private fun createNotification(title: String, body: String): Notification {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            this, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setSilent(true)
            .build()
    }
}

class FocusNotificationManager(private val context: Context) {

    fun startForegroundService(title: String, body: String) {
        try {
            val intent = Intent(context, FocusForegroundService::class.java).apply {
                putExtra("title", title)
                putExtra("body", body)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (e: Exception) {
            android.util.Log.e("FocusNotificationManager", "Failed to start foreground service", e)
        }
    }

    fun updateNotification(title: String, body: String) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, FocusForegroundService.CHANNEL_ID)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setSilent(true)
            .build()

        notificationManager.notify(FocusForegroundService.NOTIFICATION_ID, notification)
    }

    fun playAlert(title: String, body: String, soundEnabled: Boolean, vibrationEnabled: Boolean) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }

        val pendingIntent = PendingIntent.getActivity(
            context, 0, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val channelId = FocusForegroundService.alertChannelId(soundEnabled, vibrationEnabled)

        val builder = NotificationCompat.Builder(context, channelId)
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)

        // Pre-26 the channel does not exist, so the flags are set on the
        // notification itself.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            if (soundEnabled) {
                builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
            } else {
                builder.setSilent(true)
            }
            if (vibrationEnabled) {
                builder.setVibrate(longArrayOf(0, 300, 200, 300))
            }
        }

        val notification = builder.build()
        notificationManager.notify(FocusForegroundService.NOTIFICATION_ID_ALERT, notification)

        // On API 26+ the channel owns vibration; calling the Vibrator here
        // too would buzz twice (and bypass the user's channel settings).
        if (vibrationEnabled && Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            vibrateDevice()
        }
    }

    @Suppress("DEPRECATION")
    private fun vibrateDevice() {
        val pattern = longArrayOf(0, 300, 200, 300)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vibratorManager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vibratorManager?.defaultVibrator?.vibrate(
                VibrationEffect.createWaveform(pattern, -1)
            )
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            vibrator?.vibrate(VibrationEffect.createWaveform(pattern, -1))
        } else {
            // API 24-25: VibrationEffect does not exist.
            val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            vibrator?.vibrate(pattern, -1)
        }
    }

    fun stopForegroundService() {
        val intent = Intent(context, FocusForegroundService::class.java)
        context.stopService(intent)
    }
}
