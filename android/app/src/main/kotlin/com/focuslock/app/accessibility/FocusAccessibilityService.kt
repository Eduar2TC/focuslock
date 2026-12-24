package com.focuslock.app.accessibility

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import com.focuslock.app.blocking.BlockingState
import com.focuslock.app.blocking.BlockingStateStore
import com.focuslock.app.usage.AppUsageManager

class FocusAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "FocusAccessibility"

        /// Extra que marca el intent de intercepción: la UI lo consume para
        /// abrir la página de intervención sea cual sea la ruta activa
        /// (REQ-BLK-34).
        const val EXTRA_FROM_BLOCKING = "fromBlocking"

        private var instance: FocusAccessibilityService? = null
        private var blockedPackages: Set<String> = emptySet()
        private var isBlockingActive = false
        private var allowEmergencyExit = false
        private var lastBlockedPackage: String? = null

        /// Ventana para ignorar la misma intercepción detectada dos veces
        /// (evento de ventana + chequeo de primer plano). Sin ella un solo
        /// lanzamiento sumaba varios intentos y reabría la página de bloqueo
        /// (REQ-BLK-15).
        private const val DUPLICATE_WINDOW_MS = 500L
        private var lastHandledPackage: String? = null
        private var lastHandledAtMs: Long = 0L

        /// UsageStats can lag behind the window-state event during a launch.
        /// If the blocked app does not look foreground yet, re-check briefly
        /// instead of dropping the event: a late event from FocusLock must
        /// still be ignored, but a real launch must not be lost (REQ-BLK-34).
        private const val FOREGROUND_RETRY_INTERVAL_MS = 250L
        private const val FOREGROUND_RETRY_MAX_MS = 1500L
        private var retryPackage: String? = null
        private var retryStartedAtMs: Long = 0L

        /// Intercepciones pendientes desde el último consumo. Un slot único
        /// perdía los intentos rápidos (REQ-BLK-35).
        private var pendingAttempts: Int = 0

        /// Session the armed state belongs to. Used to drop a stale persisted
        /// state whose session already ended (REQ-BLK-33).
        private var armedSessionId: String? = null

        /// Foreground checks query UsageStats, which can take a few hundred
        /// milliseconds. Running that on the caller thread (the method channel
        /// or the service callback) blocks input and the UI, so it is posted
        /// to a dedicated background thread (REQ-BLK-12).
        private val workerThread: HandlerThread by lazy {
            HandlerThread("focuslock-foreground").apply { start() }
        }
        private val worker: Handler by lazy { Handler(workerThread.looper) }

        private fun checkForegroundAsync() {
            worker.post { instance?.checkForegroundApp() }
        }

        fun isRunning(): Boolean = instance != null

        fun getAndClearLastBlockedPackage(): String? {
            val blocked = lastBlockedPackage
            lastBlockedPackage = null
            return blocked
        }

        /// Devuelve cuántas intercepciones quedaron pendientes y las consume.
        fun getAndClearPendingAttempts(): Int {
            val count = pendingAttempts
            pendingAttempts = 0
            return count
        }

        /// Limpia el intento pendiente. Se llama al terminar la sesión para
        /// que un intento no se atribuya a la sesión siguiente (REQ-BLK-35).
        fun clearPendingAttempts() {
            lastBlockedPackage = null
            pendingAttempts = 0
            lastHandledPackage = null
            lastHandledAtMs = 0L
            retryPackage = null
            retryStartedAtMs = 0L
        }

        /// Reads the pending attempt without consuming it, so the caller can
        /// validate that a session is active before counting it (REQ-BLK-15).
        fun peekLastBlockedPackage(): String? = lastBlockedPackage

        fun isPermissionGranted(context: Context): Boolean {
            val expected = ComponentName(context, FocusAccessibilityService::class.java)
            val enabledServices = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false
            val colonSplitter = TextUtils.SimpleStringSplitter(':')
            colonSplitter.setString(enabledServices)
            while (colonSplitter.hasNext()) {
                val raw = colonSplitter.next()
                // Compare parsed components, not raw strings: the settings value
                // may use the short form (pkg/.Class) or the long form
                // (pkg/pkg.Class) for the same service.
                val parsed = ComponentName.unflattenFromString(raw) ?: continue
                if (parsed == expected) {
                    return true
                }
            }
            return false
        }

        fun setBlockedPackages(packages: Set<String>) {
            blockedPackages = packages
        }

        fun setBlockingActive(active: Boolean) {
            isBlockingActive = active
            // A window-state event only fires on a transition. If blocking is
            // armed while a blocked app is already in front (session start,
            // or restore after a kill), nothing would kick the user out, so
            // check the foreground app once right away.
            if (active) checkForegroundAsync()
        }

        fun setAllowEmergencyExit(allowed: Boolean) {
            allowEmergencyExit = allowed
        }

        fun setArmedSession(sessionId: String?) {
            armedSessionId = sessionId
        }

        /**
         * Re-arms the in-memory blocking state from the native persisted
         * state. Called when the service reconnects (process kill, restart)
         * so blocking does not depend on Dart being alive.
         *
         * A persisted state whose session already ended is dropped instead of
         * re-armed: an orphaned block must not trap the user (REQ-BLK-33).
         */
        fun restoreFromStore(context: Context) {
            val state = BlockingStateStore.read(context) ?: return
            if (!state.armed) return

            // La validación abre SQLite: no puede correr en el hilo principal
            // (REQ-BLK-40). Se hace en el worker y se rearma allí.
            val appContext = context.applicationContext
            val sessionId = state.sessionId
            worker.post {
                val active = sessionId == null || isSessionStillActive(appContext, sessionId)
                if (!active) {
                    Log.d(TAG, "Dropping stale blocking state for session $sessionId")
                    BlockingStateStore.clear(appContext)
                    return@post
                }
                blockedPackages = state.packages
                allowEmergencyExit = state.allowEmergencyExit
                armedSessionId = sessionId
                isBlockingActive = true
                checkForegroundAsync()
            }
        }

        /**
         * True when [sessionId] still maps to a running or paused row in the
         * app database. Fails open (returns true) when the database cannot be
         * read: a missing DB must not silently drop a live block.
         */
        private fun isSessionStillActive(context: Context, sessionId: String): Boolean {
            return try {
                val db = findDatabase(context) ?: return true
                android.database.sqlite.SQLiteDatabase.openDatabase(
                    db.path, null, android.database.sqlite.SQLiteDatabase.OPEN_READONLY
                ).use { database ->
                    database.rawQuery(
                        "SELECT status FROM focus_sessions WHERE id = ? LIMIT 1",
                        arrayOf(sessionId)
                    ).use { cursor ->
                        if (!cursor.moveToFirst()) return true
                        val status = cursor.getString(0)
                        status == "running" || status == "paused" || status == "preparing"
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to validate session $sessionId", e)
                true
            }
        }

        /**
         * Locates the drift database. Dart opens it through
         * getApplicationDocumentsDirectory(), which on Android is
         * app_flutter/, not the platform databases/ directory that
         * getDatabasePath() points at.
         */
        private fun findDatabase(context: Context): java.io.File? {
            val candidates = listOf(
                java.io.File(context.filesDir.parentFile, "app_flutter/focuslock.sqlite3"),
                context.getDatabasePath("focuslock.sqlite3")
            )
            return candidates.firstOrNull { it.exists() }
        }

        fun currentStatus(context: Context): Map<String, Any?> {
            val state = BlockingStateStore.read(context)
            // Armed is true if the in-memory flag is set or the persisted
            // state says so: the service re-arms from the store on connect,
            // so a not-yet-bound service must not look disarmed.
            val armed = isBlockingActive || (state?.armed == true)
            val packages = if (isBlockingActive) blockedPackages else (state?.packages ?: emptySet())
            val exit = if (isBlockingActive) allowEmergencyExit else (state?.allowEmergencyExit ?: false)
            return mapOf(
                "armed" to armed,
                "serviceBound" to isRunning(),
                "permissionEnabled" to isPermissionGranted(context),
                "packages" to packages.toList(),
                "allowEmergencyExit" to exit,
                "sessionId" to state?.sessionId,
                "lastError" to null
            )
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!isBlockingActive) return

        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {

            val packageName = event.packageName?.toString() ?: return

            if (packageName == this.packageName) {
                // Al cambiar de FocusLock a una app bloqueada, Android puede
                // entregar primero el evento de nuestra propia ventana. Usarlo
                // para revisar el primer plano evita perder el intento.
                checkForegroundAsync()
                return
            }

            if (blockedPackages.contains(packageName)) {
                handleForegroundPackage(packageName)
            } else {
                // Red de seguridad: el evento de la app bloqueada puede
                // perderse si Android lo agrupa con otro cambio de ventana.
                // Revisar el primer plano real en cada cambio evita que una
                // app bloqueada quede abierta sin interceptar (REQ-BLK-11).
                checkForegroundAsync()
            }
        }
    }

    @Synchronized
    private fun handleForegroundPackage(packageName: String) {
        if (!blockedPackages.contains(packageName)) return
        // Un evento tardío de la app bloqueada (draw de su ventana, etc.) puede
        // llegar cuando FocusLock ya está al frente. Si la app bloqueada no es
        // la app en primer plano, no es un intento nuevo: contarlo reabría la
        // página de bloqueo justo en el primer tap de "Volver al enfoque".
        // Pero UsageStats puede tardar en actualizarse al lanzar la app, así
        // que se reverifica antes de descartar el evento.
        val foreground = currentForegroundPackage(packageName)
        if (foreground != null && foreground != packageName) {
            scheduleForegroundRetry(packageName)
            return
        }
        processBlockedApp(packageName)
    }

    private fun currentForegroundPackage(packageName: String): String? {
        return try {
            AppUsageManager(this).getCurrentForegroundApp()?.packageName
        } catch (e: Exception) {
            Log.e(TAG, "Failed to check foreground before handling $packageName", e)
            null
        }
    }

    @Synchronized
    private fun scheduleForegroundRetry(packageName: String) {
        val now = SystemClock.elapsedRealtime()
        if (retryPackage == packageName && now - retryStartedAtMs < FOREGROUND_RETRY_MAX_MS) {
            return
        }
        retryPackage = packageName
        retryStartedAtMs = now
        worker.postDelayed({ retryForeground(packageName, now) }, FOREGROUND_RETRY_INTERVAL_MS)
    }

    @Synchronized
    private fun retryForeground(packageName: String, startedAtMs: Long) {
        if (retryPackage != packageName || retryStartedAtMs != startedAtMs) return
        if (!isBlockingActive || !blockedPackages.contains(packageName)) {
            retryPackage = null
            retryStartedAtMs = 0L
            return
        }
        val now = SystemClock.elapsedRealtime()
        val foreground = currentForegroundPackage(packageName)
        if (foreground == packageName || foreground == null) {
            retryPackage = null
            retryStartedAtMs = 0L
            processBlockedApp(packageName)
            return
        }
        if (now - startedAtMs >= FOREGROUND_RETRY_MAX_MS) {
            retryPackage = null
            retryStartedAtMs = 0L
            Log.d(TAG, "Ignored non-foreground event: $packageName (foreground: $foreground)")
            return
        }
        worker.postDelayed({ retryForeground(packageName, startedAtMs) }, FOREGROUND_RETRY_INTERVAL_MS)
    }

    @Synchronized
    private fun processBlockedApp(packageName: String) {
        val now = SystemClock.elapsedRealtime()
        if (packageName == lastHandledPackage &&
            now - lastHandledAtMs < DUPLICATE_WINDOW_MS
        ) {
            return
        }
        lastHandledPackage = packageName
        lastHandledAtMs = now
        Log.d(TAG, "Blocked app detected: $packageName")
        lastBlockedPackage = packageName
        pendingAttempts += 1
        if (!allowEmergencyExit) {
            navigateToFocusApp()
        }
    }

    /// Safety net for the case where no window-state event arrives because a
    /// blocked app was already in the foreground when blocking started.
    private fun checkForegroundApp() {
        if (!isBlockingActive) return
        val foreground = try {
            AppUsageManager(this).getCurrentForegroundApp()?.packageName
        } catch (e: Exception) {
            Log.e(TAG, "Failed to read foreground app", e)
            null
        } ?: return
        if (foreground == this.packageName) return
        handleForegroundPackage(foreground)
    }

    private fun navigateToFocusApp() {
        try {
            val intent = Intent(this, com.focuslock.app.MainActivity::class.java).apply {
                // Reuse the single FocusLock task instead of stacking a new one
                // per interception (ADR-006).
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                // Marca la intercepción: la UI la consume para abrir la
                // página de intervención aunque la ruta activa sea otra
                // (REQ-BLK-34).
                putExtra(EXTRA_FROM_BLOCKING, true)
            }
            startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to bring FocusLock to front", e)
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility service interrupted")
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this

        // Configure defensively: if anything here throws, Android marks the
        // service as crashed and the system settings screen shows
        // "Not working". A failure to configure must not take the service down.
        try {
            val info = serviceInfo
            if (info != null) {
                // Only window-state changes matter (app switches). Content
                // changes fire on every scroll and burn battery for nothing.
                info.eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
                info.feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
                info.flags = AccessibilityServiceInfo.FLAG_INCLUDE_NOT_IMPORTANT_VIEWS
                info.notificationTimeout = 0
                serviceInfo = info
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to configure service info", e)
        }

        Log.d(TAG, "Accessibility service connected")

        // Re-arm from the native persisted state: after a process kill the
        // companion statics are gone, and Dart may not be running.
        try {
            restoreFromStore(this)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to restore blocking state", e)
        }

        // If the service was restarted mid-session while a blocked app was
        // already in front, no window-state event will arrive on its own.
        try {
            if (isBlockingActive) checkForegroundAsync()
        } catch (e: Exception) {
            Log.e(TAG, "Failed to check foreground app", e)
        }
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
        Log.d(TAG, "Accessibility service destroyed")
    }
}