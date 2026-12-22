package com.focuslock.app.bridge

import android.app.Activity
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import com.focuslock.app.accessibility.FocusAccessibilityService
import com.focuslock.app.blocking.BlockingState
import com.focuslock.app.blocking.BlockingStateStore
import com.focuslock.app.usage.AppUsageManager
import com.focuslock.app.notifications.FocusNotificationManager

class FocusMethodChannel(
    private val activity: Activity,
    private val channel: MethodChannel
) {
    private val usageManager = AppUsageManager(activity)
    private val notificationManager = FocusNotificationManager(activity)

    /// Avisa a Dart de que la actividad se abrió por una intercepción, para
    /// que abra la página de intervención sea cual sea la ruta activa
    /// (REQ-BLK-34).
    fun notifyBlockedInterception() {
        channel.invokeMethod("blockedInterception", null)
    }

    fun configure() {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "getInstalledApps" -> {
                        val apps = usageManager.getInstalledApps()
                        result.success(apps.map { app ->
                            mapOf(
                                "packageName" to app.packageName,
                                "appName" to app.appName,
                                "icon" to app.icon
                            )
                        })
                    }
                    "hasRequiredPermissions" -> {
                        val hasUsage = usageManager.hasUsageStatsPermission()
                        val enabledInSettings =
                            FocusAccessibilityService.isPermissionGranted(activity)
                        val running = FocusAccessibilityService.isRunning()
                        val notificationsEnabled = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            activity.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                                android.content.pm.PackageManager.PERMISSION_GRANTED
                        } else {
                            true
                        }
                        result.success(mapOf(
                            "usageStats" to hasUsage,
                            // Enabled in system settings (the user granted it).
                            "accessibility" to (enabledInSettings || running),
                            // Actually bound: the service is connected and can
                            // intercept. Enabled-but-not-bound cannot block.
                            "accessibilityRunning" to running,
                            // API 33+: the session still blocks without it, but
                            // the user should know the notification is hidden
                            // (REQ-BLK-29 / REQ-PERM-09).
                            "notifications" to notificationsEnabled
                        ))
                    }
                    "openUsageSettings" -> {
                        usageManager.openUsageStatsSettings()
                        result.success(null)
                    }
                    "openAccessibilitySettings" -> {
                        usageManager.openAccessibilitySettings()
                        result.success(null)
                    }
                    "startBlocking" -> {
                        val args = call.arguments as? Map<String, Any>
                        if (args == null) {
                            result.error("INVALID_ARGUMENTS", "Expected a map with packages and allowEmergencyExit", null)
                            return@setMethodCallHandler
                        }
                        val packages = args["packages"] as? List<String>
                        if (packages == null) {
                            result.error("INVALID_ARGUMENTS", "Expected a list of package names", null)
                            return@setMethodCallHandler
                        }
                        val allowEmergencyExit = args["allowEmergencyExit"] as? Boolean ?: false
                        val sessionId = args["sessionId"] as? String
                        val task = args["task"] as? String
                        val phaseEndAtMs = (args["phaseEndAtMs"] as? Number)?.toLong()
                        val packagesSet = packages.toSet()

                        // Persist first so a reconnect after a process kill
                        // can re-arm without Dart (ADR-001).
                        BlockingStateStore.save(
                            activity,
                            BlockingState(
                                sessionId = sessionId,
                                armed = true,
                                packages = packagesSet,
                                allowEmergencyExit = allowEmergencyExit,
                                task = task,
                                notificationTitle = null,
                                notificationBody = null,
                                phaseEndAtMs = phaseEndAtMs,
                                updatedAt = System.currentTimeMillis()
                            )
                        )

                        FocusAccessibilityService.setBlockedPackages(packagesSet)
                        // Set the bypass flag before arming: arming triggers an
                        // immediate foreground check that reads it.
                        FocusAccessibilityService.setAllowEmergencyExit(allowEmergencyExit)
                        FocusAccessibilityService.setArmedSession(sessionId)
                        FocusAccessibilityService.setBlockingActive(true)

                        // The state is persisted above, so the service re-arms
                        // from the store as soon as it connects. Do not fail
                        // when it is enabled but not bound yet: the user should
                        // not have to wait for the OS to bind it.
                        result.success(mapOf(
                            "armed" to true,
                            "serviceBound" to FocusAccessibilityService.isRunning(),
                            "packages" to packagesSet.toList(),
                            "allowEmergencyExit" to allowEmergencyExit
                        ))
                    }
                    "stopBlocking" -> {
                        BlockingStateStore.clear(activity)
                        FocusAccessibilityService.setBlockedPackages(emptySet())
                        FocusAccessibilityService.setArmedSession(null)
                        FocusAccessibilityService.setBlockingActive(false)
                        // Un intento pendiente no puede atribuirse a la sesión
                        // siguiente (REQ-BLK-35).
                        FocusAccessibilityService.clearPendingAttempts()
                        result.success(null)
                    }
                    "getBlockingStatus" -> {
                        result.success(FocusAccessibilityService.currentStatus(activity))
                    }
                    "getCurrentForegroundApp" -> {
                        val app = usageManager.getCurrentForegroundApp()
                        result.success(app?.let {
                            mapOf(
                                "packageName" to it.packageName,
                                "appName" to it.appName
                            )
                        })
                    }
                    "getLastBlockedAppAttempt" -> {
                        val packageName = FocusAccessibilityService.getAndClearLastBlockedPackage()
                        if (packageName == null) {
                            result.success(null)
                        } else {
                            val appName = try {
                                val pm = activity.packageManager
                                val appInfo = pm.getApplicationInfo(packageName, 0)
                                pm.getApplicationLabel(appInfo).toString()
                            } catch (e: Exception) {
                                packageName
                            }
                            result.success(mapOf(
                                "packageName" to packageName,
                                "appName" to appName
                            ))
                        }
                    }
                    "peekLastBlockedAppAttempt" -> {
                        // Same payload as getLastBlockedAppAttempt but leaves the
                        // attempt pending, so the caller can check for an active
                        // session before consuming it (REQ-BLK-15).
                        val packageName = FocusAccessibilityService.peekLastBlockedPackage()
                        if (packageName == null) {
                            result.success(null)
                        } else {
                            val appName = try {
                                val pm = activity.packageManager
                                val appInfo = pm.getApplicationInfo(packageName, 0)
                                pm.getApplicationLabel(appInfo).toString()
                            } catch (e: Exception) {
                                packageName
                            }
                            result.success(mapOf(
                                "packageName" to packageName,
                                "appName" to appName
                            ))
                        }
                    }
                    "consumeBlockedAttempts" -> {
                        // Consume todas las intercepciones pendientes y devuelve
                        // cuántas hubo, para contar cada intento (REQ-BLK-35).
                        result.success(FocusAccessibilityService.getAndClearPendingAttempts())
                    }
                    "startForegroundService" -> {
                        val args = call.arguments as? Map<String, Any>
                        if (args == null) {
                            result.error("INVALID_ARGUMENTS", "Expected a map with title and body", null)
                            return@setMethodCallHandler
                        }
                        val title = args["title"] as? String ?: ""
                        val body = args["body"] as? String ?: ""
                        // El copy se persiste en el mismo acto de armar: si el
                        // proceso muere en el primer minuto, el FGS no puede
                        // caer al copy genérico (REQ-BLK-38).
                        BlockingStateStore.updateNotification(activity, title, body)
                        notificationManager.startForegroundService(title, body)
                        result.success(null)
                    }
                    "updateNotification" -> {
                        val args = call.arguments as? Map<String, Any>
                        if (args == null) {
                            result.error("INVALID_ARGUMENTS", "Expected a map with title and body", null)
                            return@setMethodCallHandler
                        }
                        val title = args["title"] as? String ?: ""
                        val body = args["body"] as? String ?: ""
                        BlockingStateStore.updateNotification(activity, title, body)
                        // La clave puede venir presente con valor null al
                        // pausar: hay que borrar el fin de fase anterior, no
                        // conservarlo (REQ-BLK-39).
                        if (args.containsKey("phaseEndAtMs")) {
                            val phaseEndAtMs = (args["phaseEndAtMs"] as? Number)?.toLong()
                            BlockingStateStore.updatePhaseEnd(activity, phaseEndAtMs)
                        }
                        notificationManager.updateNotification(title, body)
                        result.success(null)
                    }
                    "stopForegroundService" -> {
                        notificationManager.stopForegroundService()
                        result.success(null)
                    }
                    "playAlert" -> {
                        val args = call.arguments as? Map<String, Any>
                        if (args == null) {
                            result.error("INVALID_ARGUMENTS", "Expected a map with title, body, soundEnabled, vibrationEnabled", null)
                            return@setMethodCallHandler
                        }
                        val title = args["title"] as? String ?: "FocusLock"
                        val body = args["body"] as? String ?: ""
                        val soundEnabled = args["soundEnabled"] as? Boolean ?: true
                        val vibrationEnabled = args["vibrationEnabled"] as? Boolean ?: true
                        notificationManager.playAlert(title, body, soundEnabled, vibrationEnabled)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                Log.e("FocusMethodChannel", "Error handling method call: ${call.method}", e)
                result.error("NATIVE_ERROR", e.message, e.stackTraceToString())
            }
        }
    }
}
