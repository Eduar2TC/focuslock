package com.focuslock.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.focuslock.app.accessibility.FocusAccessibilityService
import com.focuslock.app.bridge.FocusMethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.focuslock.app/native"
    private lateinit var focusMethodChannel: FocusMethodChannel
    private var notificationPermissionRequested = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        focusMethodChannel = FocusMethodChannel(this, channel)
        focusMethodChannel.configure()
        // Arranque en frío desde una intercepción: avisa a Dart para que
        // abra la página de intervención (REQ-BLK-34).
        if (intent?.getBooleanExtra(FocusAccessibilityService.EXTRA_FROM_BLOCKING, false) == true) {
            focusMethodChannel.notifyBlockedInterception()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // La app ya estaba viva (p. ej. en /home): la intercepción llega como
        // intent nuevo y hay que avisar a Dart (REQ-BLK-34).
        if (intent.getBooleanExtra(FocusAccessibilityService.EXTRA_FROM_BLOCKING, false)) {
            focusMethodChannel.notifyBlockedInterception()
        }
    }

    override fun onResume() {
        super.onResume()
        requestNotificationPermissionIfNeeded()
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (notificationPermissionRequested) return
        if (ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        notificationPermissionRequested = true
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATION_PERMISSION
        )
    }

    companion object {
        private const val REQUEST_NOTIFICATION_PERMISSION = 1001
    }
}
