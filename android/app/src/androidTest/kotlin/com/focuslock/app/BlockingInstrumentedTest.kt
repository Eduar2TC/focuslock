package com.focuslock.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.focuslock.app.accessibility.FocusAccessibilityService
import com.focuslock.app.blocking.BlockingState
import com.focuslock.app.blocking.BlockingStateStore
import com.focuslock.app.notifications.FocusForegroundService
import com.focuslock.app.notifications.FocusNotificationManager
import java.io.File
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Instrumented tests for native blocking state (ADR-001):
 * persistence, re-arm on reconnect and FGS restart copy.
 */
@RunWith(AndroidJUnit4::class)
class BlockingInstrumentedTest {

    private lateinit var context: Context
    private lateinit var dbFile: File

    @Before
    fun setUp() {
        context = ApplicationProvider.getApplicationContext()
        resetInMemory()
        BlockingStateStore.clear(context)
        // Same path Dart uses: app_flutter/focuslock.sqlite3
        dbFile = File(context.filesDir.parentFile, "app_flutter/focuslock.sqlite3")
        dbFile.parentFile?.mkdirs()
        dbFile.delete()
        SQLiteDatabase.openOrCreateDatabase(dbFile, null).use { db ->
            db.execSQL(
                "CREATE TABLE IF NOT EXISTS focus_sessions (id TEXT PRIMARY KEY, status TEXT)"
            )
            db.delete("focus_sessions", null, null)
        }
    }

    @After
    fun tearDown() {
        resetInMemory()
        BlockingStateStore.clear(context)
        dbFile.delete()
    }

    private fun resetInMemory() {
        FocusAccessibilityService.setBlockingActive(false)
        FocusAccessibilityService.setBlockedPackages(emptySet())
        FocusAccessibilityService.setArmedSession(null)
        FocusAccessibilityService.clearPendingAttempts()
    }

    private fun seedSession(id: String, status: String) {
        SQLiteDatabase.openDatabase(dbFile.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
            db.execSQL(
                "INSERT OR REPLACE INTO focus_sessions (id, status) VALUES (?, ?)",
                arrayOf(id, status)
            )
        }
    }

    private fun state(sessionId: String) = BlockingState(
        sessionId = sessionId,
        armed = true,
        packages = setOf("com.example.blocked"),
        allowEmergencyExit = false,
        task = "Deep work",
        notificationTitle = "Sesion de Enfoque Activa",
        notificationBody = "Deep work - 20 minutos restantes",
        phaseEndAtMs = System.currentTimeMillis() + 20 * 60_000L,
        updatedAt = System.currentTimeMillis(),
    )

    private fun waitFor(timeoutMs: Long = 2_000L, condition: () -> Boolean): Boolean {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < deadline) {
            if (condition()) return true
            Thread.sleep(25)
        }
        return condition()
    }

    @Test
    fun blockingStateStoreRoundTripAndClear() {
        assertNull(BlockingStateStore.read(context))

        val saved = state("it-roundtrip")
        BlockingStateStore.save(context, saved)
        val read = BlockingStateStore.read(context)
        assertNotNull(read)
        assertEquals("it-roundtrip", read!!.sessionId)
        assertTrue(read.armed)
        assertEquals(setOf("com.example.blocked"), read.packages)
        assertEquals("Deep work", read.task)
        assertEquals("Sesion de Enfoque Activa", read.notificationTitle)

        BlockingStateStore.updateNotification(context, "Nuevo titulo", "Nuevo cuerpo")
        BlockingStateStore.updatePhaseEnd(context, null)
        val updated = BlockingStateStore.read(context)!!
        assertEquals("Nuevo titulo", updated.notificationTitle)
        assertEquals("Nuevo cuerpo", updated.notificationBody)
        assertNull(updated.phaseEndAtMs)

        BlockingStateStore.clear(context)
        assertNull(BlockingStateStore.read(context))
    }

    @Test
    fun restoreFromStoreRearmsAnActiveSession() {
        seedSession("it-active", "running")
        BlockingStateStore.save(context, state("it-active"))
        // restoreFromStore reads the state synchronously and validates the
        // session on its worker; clearing the store lets us observe that the
        // in-memory state was re-armed.
        FocusAccessibilityService.restoreFromStore(context)
        BlockingStateStore.clear(context)

        assertTrue(
            "service did not re-arm the persisted state",
            waitFor {
                val status = FocusAccessibilityService.currentStatus(context)
                status["armed"] == true &&
                    (status["packages"] as List<*>).contains("com.example.blocked")
            }
        )
    }

    @Test
    fun restoreFromStoreDropsEndedSession() {
        seedSession("it-ended", "cancelled")
        BlockingStateStore.save(context, state("it-ended"))

        FocusAccessibilityService.restoreFromStore(context)

        assertTrue(
            "stale persisted state was not cleared",
            waitFor { BlockingStateStore.read(context) == null }
        )
        assertFalse(FocusAccessibilityService.currentStatus(context)["armed"] as Boolean)
    }

    @Test
    fun foregroundServiceRestartUsesPersistedCopyAndRecomputes() {
        val persisted = state("it-restart").copy(
            notificationBody = "Deep work - 25 minutos restantes",
            phaseEndAtMs = System.currentTimeMillis() + 3 * 60_000L,
        )

        // START_STICKY restart: null intent, copy from the store, minutes
        // recomputed from phaseEndAtMs (REQ-BLK-03 / REQ-BLK-32).
        val (title, body) = FocusForegroundService.resolveStartContent(
            intentTitle = null,
            intentBody = null,
            persisted = persisted,
            isRestart = true,
        )
        assertEquals("Sesion de Enfoque Activa", title)
        assertEquals("Deep work - 3 minutos restantes", body)

        // A normal start keeps the copy sent by Dart.
        val (freshTitle, freshBody) = FocusForegroundService.resolveStartContent(
            intentTitle = "Titulo nuevo",
            intentBody = "Deep work - 9 minutos restantes",
            persisted = persisted,
            isRestart = false,
        )
        assertEquals("Titulo nuevo", freshTitle)
        assertEquals("Deep work - 9 minutos restantes", freshBody)

        // No persisted copy: generic fallback instead of crashing.
        val (fallbackTitle, fallbackBody) = FocusForegroundService.resolveStartContent(
            intentTitle = null,
            intentBody = null,
            persisted = null,
            isRestart = true,
        )
        assertEquals("FocusLock", fallbackTitle)
        assertEquals("Focus session active", fallbackBody)
    }

    @Test
    fun alertChannelsRespectSoundAndVibrationPreferences() {
        val manager = context.getSystemService(NotificationManager::class.java)
        FocusForegroundService.ensureAlertChannels(manager)

        fun channelFor(sound: Boolean, vibration: Boolean): NotificationChannel {
            val id = FocusForegroundService.alertChannelId(sound, vibration)
            val channel: NotificationChannel? = manager.getNotificationChannel(id)
            assertNotNull("missing alert channel $id", channel)
            return channel!!
        }

        // Both on: loud channel (REQ-BLK-27 / REQ-BLK-28).
        var channel = channelFor(sound = true, vibration = true)
        assertNotNull("both: sound", channel.sound)
        assertTrue("both: vibration", channel.shouldVibrate())

        // Sound on, vibration off: no vibration on the channel.
        channel = channelFor(sound = true, vibration = false)
        assertNotNull("sound only: sound", channel.sound)
        assertFalse("sound only: vibration", channel.shouldVibrate())

        // Sound off, vibration on: silent channel with vibration.
        channel = channelFor(sound = false, vibration = true)
        assertNull("vibration only: sound", channel.sound)
        assertTrue("vibration only: vibration", channel.shouldVibrate())

        // Both off: silent channel.
        channel = channelFor(sound = false, vibration = false)
        assertNull("silent: sound", channel.sound)
        assertFalse("silent: vibration", channel.shouldVibrate())
    }

    private fun grantNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val pfd = InstrumentationRegistry.getInstrumentation().uiAutomation
                .executeShellCommand("pm grant ${context.packageName} android.permission.POST_NOTIFICATIONS")
            ParcelFileDescriptor.AutoCloseInputStream(pfd).use { it.readBytes() }
        }
    }

    @Test
    fun foregroundServiceNullIntentRestartRearmsAndRecomputesCopy() {
        grantNotificationPermission()
        seedSession("it-null-intent", "running")
        BlockingStateStore.save(
            context,
            state("it-null-intent").copy(
                notificationBody = "Deep work - 25 minutos restantes",
                phaseEndAtMs = System.currentTimeMillis() + 3 * 60_000L,
            )
        )

        val manager = context.getSystemService(NotificationManager::class.java)
        context.startForegroundService(Intent(context, FocusForegroundService::class.java))
        try {
            assertTrue(
                "foreground service did not start",
                waitFor { FocusForegroundService.currentInstanceForTest != null }
            )
            val service = FocusForegroundService.currentInstanceForTest!!
            // START_STICKY restart: null intent, copy from the store and
            // minutes recomputed from phaseEndAtMs (REQ-BLK-03 / REQ-BLK-32).
            assertEquals(Service.START_STICKY, service.onStartCommand(null, 0, 2))

            val posted = waitFor {
                manager.activeNotifications.any { active ->
                    active.id == FocusForegroundService.NOTIFICATION_ID &&
                        active.notification.extras
                            .getCharSequence(Notification.EXTRA_TEXT)?.toString() ==
                        "Deep work - 3 minutos restantes"
                }
            }
            assertTrue(
                "restarted service did not recompute the persisted copy: " +
                    manager.activeNotifications.joinToString { active ->
                        "${active.id}:" +
                            active.notification.extras
                                .getCharSequence(Notification.EXTRA_TEXT)?.toString()
                    },
                posted
            )

            val rearmed = waitFor {
                val status = FocusAccessibilityService.currentStatus(context)
                status["armed"] == true &&
                    (status["packages"] as List<*>).contains("com.example.blocked")
            }
            assertTrue("restarted service did not re-arm blocking from the store", rearmed)
        } finally {
            context.stopService(Intent(context, FocusForegroundService::class.java))
            waitFor { FocusForegroundService.currentInstanceForTest == null }
        }
    }

    @Test
    fun playAlertPostsNotificationOnSelectedChannel() {
        grantNotificationPermission()
        val manager = context.getSystemService(NotificationManager::class.java)
        FocusForegroundService.ensureAlertChannels(manager)
        val alerts = FocusNotificationManager(context)

        val combos = listOf(
            true to true,
            true to false,
            false to true,
            false to false,
        )
        for ((sound, vibration) in combos) {
            val expected = FocusForegroundService.alertChannelId(sound, vibration)
            alerts.playAlert("Alerta", "Prueba", sound, vibration)
            val posted = waitFor {
                manager.activeNotifications.any { active ->
                    active.id == FocusForegroundService.NOTIFICATION_ID_ALERT &&
                        (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            active.notification.channelId == expected)
                }
            }
            assertTrue(
                "alert not posted on $expected (sound=$sound, vibration=$vibration)",
                posted
            )
            manager.cancel(FocusForegroundService.NOTIFICATION_ID_ALERT)
            waitFor {
                manager.activeNotifications.none {
                    it.id == FocusForegroundService.NOTIFICATION_ID_ALERT
                }
            }
        }
    }
}
