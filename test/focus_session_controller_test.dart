import 'package:flutter_test/flutter_test.dart';
import 'package:focuslock/core/database/app_database.dart' hide FocusSession;
import 'package:focuslock/core/models/app_models.dart';
import 'package:focuslock/core/services/active_run_store.dart';
import 'package:focuslock/core/services/native_focus_service.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/features/focus/data/repositories/focus_session_repository.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/focus/domain/usecases/pomodoro_engine.dart';
import 'package:focuslock/features/focus/presentation/controllers/focus_session_controller.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingNativeService extends NativeFocusService {
  final List<({List<String> packages, bool allowEmergencyExit})>
      blockingCalls = [];
  int updateNotificationCalls = 0;
  bool failStartBlocking = false;
  bool armed = false;

  @override
  Future<void> startBlocking(List<String> packageNames,
      {bool allowEmergencyExit = false,
      String? sessionId,
      String? task,
      int? phaseEndAtMs}) async {
    if (failStartBlocking) {
      throw Exception('Failed to start blocking: service not connected');
    }
    blockingCalls.add(
        (packages: packageNames, allowEmergencyExit: allowEmergencyExit));
    armed = true;
  }

  @override
  Future<void> stopBlocking() async {
    armed = false;
  }

  @override
  Future<BlockingStatus> getBlockingStatus() async {
    return BlockingStatus(
      armed: armed,
      serviceBound: true,
      permissionEnabled: true,
      packages: blockingCalls.isEmpty ? const [] : blockingCalls.last.packages,
      allowEmergencyExit:
          blockingCalls.isEmpty ? false : blockingCalls.last.allowEmergencyExit,
    );
  }

  @override
  Future<void> startForegroundService(String title, String body) async {}

  @override
  Future<void> updateNotification(String title, String body,
      {int? phaseEndAtMs}) async {
    updateNotificationCalls++;
  }

  @override
  Future<void> stopForegroundService() async {}

  @override
  Future<void> playAlert({
    required String title,
    required String body,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {}
}

// A single shared instance: constructing AppDatabase more than once makes
// drift warn about potential race conditions even with lazy connections.
final _sharedDatabase = AppDatabase();

class _InMemorySessionRepository extends FocusSessionRepository {
  _InMemorySessionRepository()
      // LazyDatabase never opens a connection because this fake overrides
      // every method the controller calls; it only satisfies the type.
      : super(_sharedDatabase);

  final List<FocusSession> saved = [];

  @override
  Future<int> saveSession(FocusSession session) async {
    saved.add(session);
    return saved.length;
  }

  @override
  Future<void> updateSession(FocusSession session, {int? rowId}) async {
    saved.add(session);
  }

  @override
  Future<void> invalidateActiveSessions() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _RecordingNativeService native;
  late _InMemorySessionRepository repository;
  late FocusSessionController controller;
  late PomodoroEngine engine;
  late ActiveRunStore runStore;
  late SharedPreferences prefs;

  Future<void> _seedBlockedApp() async {
    await AppRepository(prefs).addBlockedApp(
      const BlockedApp(
        packageName: 'com.facebook.lite',
        appName: 'Lite',
      ),
    );
  }

  Future<void> buildController({
    String enforcementLevel = 'normal',
    bool allowEmergencyExit = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      'enforcementLevel': enforcementLevel,
      'allowEmergencyExit': allowEmergencyExit,
      'cycles': 4,
    });
    prefs = await SharedPreferences.getInstance();
    native = _RecordingNativeService();
    repository = _InMemorySessionRepository();
    engine = PomodoroEngine();
    runStore = ActiveRunStore(prefs);
    controller = FocusSessionController(
      engine,
      SettingsRepository(prefs),
      AppRepository(prefs),
      native,
      repository,
      runStore,
    );
  }

  tearDown(() {
    controller.dispose();
  });

  group('strict mode enforcement', () {
    test('startSession never enables emergency exit in strict mode', () async {
      // Bypass toggle is ON but the session is strict: the guard must win.
      await buildController(
          enforcementLevel: 'strict', allowEmergencyExit: true);

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      expect(native.blockingCalls, hasLength(1));
      expect(native.blockingCalls.single.allowEmergencyExit, isFalse);
    });

    test('recoverSession never enables emergency exit in strict mode',
        () async {
      await buildController(
          enforcementLevel: 'strict', allowEmergencyExit: true);

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      // Simulate the user returning to /focus mid-session.
      controller.recoverSession();
      await Future<void>.delayed(Duration.zero);

      expect(native.blockingCalls, hasLength(2));
      expect(
        native.blockingCalls[1].allowEmergencyExit,
        isFalse,
        reason:
            'recoverSession re-armed blocking with the raw setting, bypassing strict mode',
      );
    });

    test('normal mode keeps the user bypass preference', () async {
      await buildController(
          enforcementLevel: 'normal', allowEmergencyExit: true);

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      expect(native.blockingCalls.single.allowEmergencyExit, isTrue);
    });
  });

  group('cancel hardening', () {
    test('cancel after completion does not throw and clears the snapshot',
        () async {
      await buildController();

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);
      expect(runStore.read(), isNotNull);

      engine.complete();
      await Future<void>.delayed(Duration.zero);

      // Session already completed: cancel must swallow the invalid
      // transition instead of surfacing an unhandled async error, and must
      // still clear the snapshot.
      await expectLater(controller.cancel(), completes);
      expect(runStore.read(), isNull);
    });

    test('cancel of a running session persists a cancelled row', () async {
      await buildController();

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      await controller.cancel();

      expect(repository.saved, isNotEmpty);
      expect(repository.saved.last.status, SessionStatus.cancelled);
      expect(runStore.read(), isNull);
    });
  });

  group('blocked attempts', () {
    test('blocked attempt counter is persisted immediately', () async {
      await buildController();

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      controller.onBlockedAppAttempted('com.instagram.android');
      await Future<void>.delayed(Duration.zero);

      expect(repository.saved.last.blockedAttemptCount, 1);
      expect(repository.saved.last.status, SessionStatus.running);
    });

    test('blocked attempt keeps the paused status (REQ-LIFE-03)', () async {
      await buildController();

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      controller.pause();
      await Future<void>.delayed(Duration.zero);

      controller.onBlockedAppAttempted('com.instagram.android');
      await Future<void>.delayed(Duration.zero);

      expect(repository.saved.last.status, SessionStatus.paused);
      expect(repository.saved.last.blockedAttemptCount, 1);
    });
  });

  group('notification sync', () {
    test('phase change from focus to break updates the notification',
        () async {
      await buildController();

      controller.prepareSession('Deep work', durationMinutes: 25);
      controller.startSession();
      await Future<void>.delayed(Duration.zero);

      final baseline = native.updateNotificationCalls;
      engine.startBreak(const Duration(minutes: 5));
      await Future<void>.delayed(Duration.zero);

      expect(native.updateNotificationCalls, greaterThan(baseline));
    });
  });

  group('blocking status and errors', () {
    test('startSession exposes the effective blocking status', () async {
      await buildController();
      await _seedBlockedApp();

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      expect(controller.blockingError, isNull);
      expect(controller.blockingStatus, isNotNull);
      expect(controller.blockingStatus!.effective, isTrue);
      expect(controller.blockingStatus!.packages, isNotEmpty);
    });

    test('startSession records blockingError when the native arm fails',
        () async {
      await buildController();
      native.failStartBlocking = true;

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      expect(controller.blockingError, isNotNull);
      expect(controller.blockingStatus!.effective, isFalse);
    });

    test('cancel clears blockingError and reports not armed', () async {
      await buildController();
      await _seedBlockedApp();

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();
      await controller.cancel();

      expect(controller.blockingError, isNull);
      expect(controller.blockingStatus!.effective, isFalse);
    });
  });

  group('rearmBlocking', () {
    test('re-arms with the current blocked list while a session is active',
        () async {
      await buildController();
      await _seedBlockedApp();

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();
      expect(native.blockingCalls.single.packages, ['com.facebook.lite']);

      // User adds another app mid-session.
      await AppRepository(prefs).addBlockedApp(
        const BlockedApp(packageName: 'com.duolingo', appName: 'Duolingo'),
      );
      await controller.rearmBlocking();

      expect(native.blockingCalls.last.packages,
          containsAll(['com.facebook.lite', 'com.duolingo']));
    });

    test('does nothing when no session is active', () async {
      await buildController();
      await _seedBlockedApp();

      await controller.rearmBlocking();

      expect(native.blockingCalls, isEmpty);
    });
  });

  group('strict mode fail-closed', () {
    test('aborts a strict session when blocking cannot be armed', () async {
      await buildController(enforcementLevel: 'strict');
      await _seedBlockedApp();
      native.failStartBlocking = true;

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      expect(controller.state!.session.isCancelled, isTrue);
      expect(controller.blockingError, isNotNull);
    });

    test('keeps a normal session running when blocking cannot be armed',
        () async {
      await buildController(enforcementLevel: 'normal');
      await _seedBlockedApp();
      native.failStartBlocking = true;

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      expect(controller.state!.session.isCancelled, isFalse);
      expect(controller.blockingError, isNotNull);
    });

    test('keeps a strict session running when blocking is effective',
        () async {
      await buildController(enforcementLevel: 'strict');
      await _seedBlockedApp();

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      expect(controller.state!.session.isCancelled, isFalse);
      expect(controller.blockingError, isNull);
    });
  });

  group('strict mode pause', () {
    test('pause is ignored in strict mode', () async {
      await buildController(enforcementLevel: 'strict');

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      controller.pause();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state!.isPaused, isFalse);
    });

    test('pause works in normal mode', () async {
      await buildController(enforcementLevel: 'normal');

      controller.prepareSession('Deep work', durationMinutes: 25);
      await controller.startSession();

      controller.pause();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state!.isPaused, isTrue);
    });
  });
}
