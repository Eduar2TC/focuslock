import 'dart:async';
import 'package:flutter/services.dart';
import 'package:focuslock/core/constants/app_constants.dart';
import 'package:focuslock/core/models/app_models.dart';

class NativeFocusService {
  static const _channel = MethodChannel(AppConstants.channelName);

  /// Emite cuando Android abre la app por una intercepción (REQ-BLK-34).
  static final StreamController<int> _interceptions =
      StreamController<int>.broadcast();
  static Stream<int> get blockedInterceptions => _interceptions.stream;

  static bool _handlerInstalled = false;

  /// Instala el handler del canal para las llamadas nativo → Dart. Se llama
  /// una vez al arrancar la app.
  static void installHandler() {
    if (_handlerInstalled) return;
    _handlerInstalled = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'blockedInterception') {
        _interceptions.add(1);
      }
      return null;
    });
  }

  Future<List<InstalledApp>> getInstalledApps() async {
    try {
      final result = await _channel.invokeMethod<List>('getInstalledApps');
      return result
              ?.map((app) =>
                  InstalledApp.fromMap(Map<String, dynamic>.from(app)))
              .toList() ??
          [];
    } on PlatformException catch (e) {
      throw Exception('Failed to get installed apps: ${e.message}');
    }
  }

  Future<Map<String, bool>> hasRequiredPermissions() async {
    try {
      final result = await _channel.invokeMethod<Map>('hasRequiredPermissions');
      return Map<String, bool>.from(result ?? {});
    } on PlatformException catch (e) {
      throw Exception('Failed to check permissions: ${e.message}');
    }
  }

  Future<void> openUsageSettings() async {
    try {
      await _channel.invokeMethod('openUsageSettings');
    } on PlatformException catch (e) {
      throw Exception('Failed to open usage settings: ${e.message}');
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      throw Exception('Failed to open accessibility settings: ${e.message}');
    }
  }

  Future<void> startBlocking(List<String> packageNames,
      {bool allowEmergencyExit = false,
      String? sessionId,
      String? task,
      int? phaseEndAtMs}) async {
    try {
      await _channel.invokeMethod('startBlocking', {
        'packages': packageNames,
        'allowEmergencyExit': allowEmergencyExit,
        'sessionId': sessionId,
        'task': task,
        'phaseEndAtMs': phaseEndAtMs,
      });
    } on PlatformException catch (e) {
      throw Exception('Failed to start blocking: ${e.message}');
    }
  }

  Future<void> stopBlocking() async {
    try {
      await _channel.invokeMethod('stopBlocking');
    } on PlatformException catch (e) {
      throw Exception('Failed to stop blocking: ${e.message}');
    }
  }

  /// Effective blocking state from the native side. Throws when the bridge is
  /// unavailable so callers can distinguish "not armed" from "unknown".
  Future<BlockingStatus> getBlockingStatus() async {
    try {
      final result = await _channel.invokeMethod<Map>('getBlockingStatus');
      if (result == null) return BlockingStatus.unknown;
      return BlockingStatus.fromMap(Map<String, dynamic>.from(result));
    } on PlatformException catch (e) {
      throw Exception('Failed to get blocking status: ${e.message}');
    }
  }

  Future<InstalledApp?> getCurrentForegroundApp() async {
    try {
      final result =
          await _channel.invokeMethod<Map>('getCurrentForegroundApp');
      return result != null
          ? InstalledApp.fromMap(Map<String, dynamic>.from(result))
          : null;
    } on PlatformException catch (e) {
      throw Exception('Failed to get foreground app: ${e.message}');
    }
  }

  /// Returns the last blocked-app attempt (if any) reported by the native
  /// accessibility service while a blocking session was active, then clears it.
  Future<Map<String, String>?> getLastBlockedAppAttempt() async {
    try {
      final result =
          await _channel.invokeMethod<Map>('getLastBlockedAppAttempt');
      if (result == null) return null;
      return Map<String, String>.from(result);
    } on PlatformException {
      return null;
    }
  }

  /// Reads the pending blocked-app attempt without clearing it, so the caller
  /// can validate that a session is active before consuming it (REQ-BLK-15).
  Future<Map<String, String>?> peekLastBlockedAppAttempt() async {
    try {
      final result =
          await _channel.invokeMethod<Map>('peekLastBlockedAppAttempt');
      if (result == null) return null;
      return Map<String, String>.from(result);
    } on PlatformException {
      return null;
    }
  }

  /// Consume todas las intercepciones pendientes y devuelve cuántas hubo,
  /// para contar cada intento y no solo el último (REQ-BLK-35).
  Future<int> consumeBlockedAttempts() async {
    try {
      final result = await _channel.invokeMethod<int>('consumeBlockedAttempts');
      return result ?? 0;
    } on PlatformException {
      return 0;
    }
  }

  Future<void> startForegroundService(String title, String body) async {
    try {
      await _channel.invokeMethod('startForegroundService', {
        'title': title,
        'body': body,
      });
    } on PlatformException catch (e) {
      throw Exception('Failed to start foreground service: ${e.message}');
    }
  }

  Future<void> updateNotification(String title, String body,
      {int? phaseEndAtMs}) async {
    try {
      await _channel.invokeMethod('updateNotification', {
        'title': title,
        'body': body,
        // La clave va siempre: null al pausar borra el fin de fase anterior
        // en el store nativo (REQ-BLK-39).
        'phaseEndAtMs': phaseEndAtMs,
      });
    } on PlatformException catch (e) {
      throw Exception('Failed to update notification: ${e.message}');
    }
  }

  Future<void> stopForegroundService() async {
    try {
      await _channel.invokeMethod('stopForegroundService');
    } on PlatformException catch (e) {
      throw Exception('Failed to stop foreground service: ${e.message}');
    }
  }

  /// [title] y [body] llegan ya localizados desde el controller.
  Future<void> playAlert({
    required String title,
    required String body,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {
    try {
      await _channel.invokeMethod('playAlert', {
        'title': title,
        'body': body,
        'soundEnabled': soundEnabled,
        'vibrationEnabled': vibrationEnabled,
      });
    } on PlatformException catch (e) {
      throw Exception('Failed to play alert: ${e.message}');
    }
  }
}