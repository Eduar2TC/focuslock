package com.focuslock.app.blocking

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * Native-persisted blocking state (ADR-001).
 *
 * The effective blocking state used to live only in the AccessibilityService
 * companion object, so a process kill left it disarmed. This store is the
 * source of truth that the service and the foreground service read when they
 * reconnect.
 */
data class BlockingState(
    val sessionId: String?,
    val armed: Boolean,
    val packages: Set<String>,
    val allowEmergencyExit: Boolean,
    val task: String?,
    val notificationTitle: String?,
    val notificationBody: String?,
    val phaseEndAtMs: Long?,
    val updatedAt: Long
)

object BlockingStateStore {
    private const val PREFS = "focuslock_blocking"
    private const val KEY = "state"

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(context: Context, state: BlockingState) {
        val json = JSONObject().apply {
            put("sessionId", state.sessionId)
            put("armed", state.armed)
            put("packages", JSONArray(state.packages.toList()))
            put("allowEmergencyExit", state.allowEmergencyExit)
            put("task", state.task)
            put("notificationTitle", state.notificationTitle)
            put("notificationBody", state.notificationBody)
            put("phaseEndAtMs", state.phaseEndAtMs)
            put("updatedAt", state.updatedAt)
        }
        prefs(context).edit().putString(KEY, json.toString()).apply()
    }

    fun read(context: Context): BlockingState? {
        val raw = prefs(context).getString(KEY, null) ?: return null
        return try {
            val json = JSONObject(raw)
            val packages = mutableSetOf<String>()
            val array = json.optJSONArray("packages")
            if (array != null) {
                for (i in 0 until array.length()) {
                    packages.add(array.getString(i))
                }
            }
            BlockingState(
                sessionId = json.optString("sessionId").takeIf { it.isNotEmpty() && it != "null" },
                armed = json.optBoolean("armed", false),
                packages = packages,
                allowEmergencyExit = json.optBoolean("allowEmergencyExit", false),
                task = json.optString("task").takeIf { it.isNotEmpty() && it != "null" },
                notificationTitle = json.optString("notificationTitle").takeIf { it.isNotEmpty() && it != "null" },
                notificationBody = json.optString("notificationBody").takeIf { it.isNotEmpty() && it != "null" },
                phaseEndAtMs = json.optLong("phaseEndAtMs", 0L).takeIf { it > 0L },
                updatedAt = json.optLong("updatedAt", 0L)
            )
        } catch (e: Exception) {
            null
        }
    }

    /** Keeps the last notification copy so a START_STICKY restart can restore it. */
    fun updateNotification(context: Context, title: String, body: String) {
        val current = read(context) ?: return
        save(context, current.copy(notificationTitle = title, notificationBody = body))
    }

    fun updatePhaseEnd(context: Context, phaseEndAtMs: Long?) {
        val current = read(context) ?: return
        save(context, current.copy(phaseEndAtMs = phaseEndAtMs))
    }

    fun clear(context: Context) {
        prefs(context).edit().remove(KEY).apply()
    }
}
