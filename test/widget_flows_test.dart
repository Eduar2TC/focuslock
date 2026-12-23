import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/core/database/app_database.dart' hide FocusSession;
import 'package:focuslock/core/models/app_models.dart';
import 'package:focuslock/core/services/active_run_store.dart';
import 'package:focuslock/core/services/native_focus_service.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/features/apps/presentation/pages/apps_page.dart';
import 'package:focuslock/features/focus/data/repositories/focus_session_repository.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/focus/domain/usecases/pomodoro_engine.dart';
import 'package:focuslock/features/focus/presentation/controllers/focus_session_controller.dart';
import 'package:focuslock/features/focus/presentation/pages/focus_page.dart';
import 'package:focuslock/features/focus/presentation/pages/home_page.dart';
import 'package:focuslock/features/focus/presentation/pages/pre_session_page.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:focuslock/features/settings/presentation/pages/settings_page.dart';
import 'package:focuslock/features/statistics/presentation/pages/statistics_page.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';

class _FakeNativeService extends NativeFocusService {
  bool accessibility = true;
  bool usageStats = true;
  bool bound = true;
  bool armed = false;
  List<String> packages = const [];

  @override
  Future<void> startBlocking(List<String> packageNames,
      {bool allowEmergencyExit = false,
      String? sessionId,
      String? task,
      int? phaseEndAtMs}) async {
    armed = true;
    packages = packageNames;
  }

  @override
  Future<void> stopBlocking() async {
    armed = false;
    packages = const [];
  }

  @override
  Future<BlockingStatus> getBlockingStatus() async {
    return BlockingStatus(
      armed: armed,
      serviceBound: bound,
      permissionEnabled: accessibility,
      packages: packages,
      allowEmergencyExit: false,
    );
  }

  @override
  Future<Map<String, bool>> hasRequiredPermissions() async {
    return {
      'usageStats': usageStats,
      'accessibility': accessibility,
      'accessibilityRunning': accessibility && bound,
      'notifications': true,
    };
  }

  @override
  Future<void> startForegroundService(String title, String body) async {}

  @override
  Future<void> updateNotification(String title, String body,
      {int? phaseEndAtMs}) async {}

  @override
  Future<void> stopForegroundService() async {}

  @override
  Future<void> playAlert({
    required String title,
    required String body,
    required bool soundEnabled,
    required bool vibrationEnabled,
  }) async {}

  @override
  Future<Map<String, String>?> peekLastBlockedAppAttempt() async => null;

  @override
  Future<Map<String, String>?> getLastBlockedAppAttempt() async => null;

  @override
  Future<int> consumeBlockedAttempts() async => 0;

  @override
  Future<InstalledApp?> getCurrentForegroundApp() async => null;
}

class _FailingAppsNativeService extends _FakeNativeService {
  int installedCalls = 0;

  @override
  Future<List<InstalledApp>> getInstalledApps() async {
    installedCalls++;
    throw Exception('boom');
  }
}

final _sharedDatabase = AppDatabase();

class _InMemorySessionRepository extends FocusSessionRepository {
  _InMemorySessionRepository() : super(_sharedDatabase);

  @override
  Future<int> saveSession(FocusSession session) async => 1;

  @override
  Future<void> updateSession(FocusSession session, {int? rowId}) async {}

  @override
  Future<void> invalidateActiveSessions() async {}

  @override
  Future<FocusSession?> getActiveSession() async => null;
}

Widget _app(Widget home, AppLocalizations l10n) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    theme: AppTheme.darkTheme,
    home: home,
  );
}

Future<FocusSessionController> _buildController(
  SharedPreferences prefs,
  _FakeNativeService native,
) async {
  // ProviderScope owns the notifier and disposes it when the tree unmounts.
  return FocusSessionController(
    PomodoroEngine(),
    SettingsRepository(prefs),
    AppRepository(prefs),
    native,
    _InMemorySessionRepository(),
    ActiveRunStore(prefs),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('en'));

  testWidgets('Settings mode selector saves the global mode', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'allowEmergencyExit': true,
      'allowCancelSession': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsRepository(prefs);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWith((ref) => settings),
      ],
      child: _app(const SettingsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(settings.enforcementLevel, 'normal');

    await tester.tap(find.text(l10n.modeStrict));
    await tester.pumpAndSettle();

    expect(settings.enforcementLevel, 'strict');
    final selector = tester.widget<SegmentedButton<String>>(
      find.byType(SegmentedButton<String>),
    );
    expect(selector.selected, contains('strict'));
    expect(find.text(l10n.modeStrictDescription), findsWidgets);

    // Strict mode disables both options at runtime: the switches show off
    // and disabled even though the stored preference stays on.
    var switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    expect(switches[0].value, isFalse);
    expect(switches[0].onChanged, isNull);
    expect(switches[1].value, isFalse);
    expect(switches[1].onChanged, isNull);
    expect(find.text(l10n.settingsStrictLocked), findsNWidgets(2));
    expect(settings.allowEmergencyExit, isTrue);
    expect(settings.allowCancelSession, isTrue);

    // Back to standard: the stored preferences apply again and are editable.
    await tester.tap(find.text(l10n.modeStandard));
    await tester.pumpAndSettle();
    switches = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    expect(switches[0].value, isTrue);
    expect(switches[0].onChanged, isNotNull);
    expect(switches[1].value, isTrue);
    expect(switches[1].onChanged, isNotNull);
    expect(find.text(l10n.settingsStrictLocked), findsNothing);
  });

  testWidgets('Strict session shows the pause-disabled notice', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'enforcementLevel': 'strict',
      'allowEmergencyExit': false,
      'cycles': 4,
    });
    final prefs = await SharedPreferences.getInstance();
    await AppRepository(prefs).addBlockedApp(
      const BlockedApp(packageName: 'com.example.app', appName: 'Example'),
    );
    final native = _FakeNativeService();
    final controller = await _buildController(prefs, native);

    controller.prepareSession('Deep work', durationMinutes: 25);
    await controller.startSession();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider
            .overrideWith((ref) => SettingsRepository(prefs)),
        appRepositoryProvider.overrideWith((ref) => AppRepository(prefs)),
        activeRunStoreProvider.overrideWith((ref) => ActiveRunStore(prefs)),
        nativeFocusServiceProvider.overrideWith((ref) => native),
        focusSessionRepositoryProvider
            .overrideWith((ref) => _InMemorySessionRepository()),
        focusSessionControllerProvider.overrideWith((ref) => controller),
      ],
      child: _app(const FocusPage(), l10n),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text(l10n.focusPauseDisabledStrict), findsOneWidget);
    expect(find.text(l10n.focusPause), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Standard mode without permissions asks before starting',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({'enforcementLevel': 'normal'});
    final prefs = await SharedPreferences.getInstance();
    final native = _FakeNativeService()..accessibility = false;
    final controller = await _buildController(prefs, native);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider
            .overrideWith((ref) => SettingsRepository(prefs)),
        appRepositoryProvider.overrideWith((ref) => AppRepository(prefs)),
        activeRunStoreProvider.overrideWith((ref) => ActiveRunStore(prefs)),
        nativeFocusServiceProvider.overrideWith((ref) => native),
        focusSessionRepositoryProvider
            .overrideWith((ref) => _InMemorySessionRepository()),
        focusSessionControllerProvider.overrideWith((ref) => controller),
      ],
      child: _app(const PreSessionPage(), l10n),
    ));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Deep work');
    await tester.pump();
    await tester.tap(find.text(l10n.presessionStartButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(l10n.presessionStandardNoBlockingTitle), findsOneWidget);
    expect(find.text(l10n.presessionStandardNoBlockingContinue), findsOneWidget);

    await tester.tap(find.text(l10n.commonCancel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.state, isNull);
  });

  testWidgets('Delete history dialog uses a destructive action and cancels',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsRepository(prefs);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider.overrideWith((ref) => settings),
      ],
      child: _app(const SettingsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text(l10n.settingsDeleteHistory),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(l10n.settingsDeleteHistory));
    await tester.pumpAndSettle();

    expect(find.text(l10n.settingsDeleteDialogTitle), findsOneWidget);
    final deleteButton = tester.widget<TextButton>(
      find.ancestor(
        of: find.text(l10n.commonDelete),
        matching: find.byType(TextButton),
      ),
    );
    expect(
      deleteButton.style?.foregroundColor?.resolve(const <WidgetState>{}),
      AppTheme.errorColor,
    );

    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(find.text(l10n.settingsDeleteDialogTitle), findsNothing);
  });

  testWidgets('Home header reflects an active session', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final native = _FakeNativeService();
    final controller = await _buildController(prefs, native);
    controller.prepareSession('Deep work', durationMinutes: 25);
    await controller.startSession();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        settingsRepositoryProvider
            .overrideWith((ref) => SettingsRepository(prefs)),
        appRepositoryProvider.overrideWith((ref) => AppRepository(prefs)),
        activeRunStoreProvider.overrideWith((ref) => ActiveRunStore(prefs)),
        nativeFocusServiceProvider.overrideWith((ref) => native),
        focusSessionRepositoryProvider
            .overrideWith((ref) => _InMemorySessionRepository()),
        focusSessionControllerProvider.overrideWith((ref) => controller),
        homeDashboardProvider.overrideWith(
          (ref) async => const HomeDashboardData(
            todayFocusTime: Duration.zero,
            todayCompletedCount: 0,
            bestStreak: 0,
            weekActivity: [false, false, false, false, false, false, false],
            recent: [],
          ),
        ),
        currentStreakProvider.overrideWith((ref) async => 0),
      ],
      child: _app(const HomePage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(find.text(l10n.homeResumeSession), findsOneWidget);
    expect(find.text(l10n.homeScheduleActive), findsOneWidget);
    expect(find.text(l10n.homeScheduleReady), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Statistics empty state offers to resume an active session',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final native = _FakeNativeService();
    final controller = await _buildController(prefs, native);
    controller.prepareSession('Deep work', durationMinutes: 25);
    await controller.startSession();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        focusSessionControllerProvider.overrideWith((ref) => controller),
        statisticsProvider.overrideWith((ref) async =>
            computeStatistics(const <FocusSession>[], 0, const [])),
      ],
      child: _app(const StatisticsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(find.text(l10n.homeResumeSession), findsOneWidget);
    expect(find.text(l10n.statsEmptyTodayCta), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Statistics error state explains the failure and retries',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var calls = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        statisticsProvider.overrideWith((ref) async {
          calls++;
          throw Exception('boom');
        }),
      ],
      child: _app(const StatisticsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(find.text(l10n.statsErrorDescription), findsOneWidget);
    expect(find.text(l10n.commonRetry), findsOneWidget);
    expect(calls, 1);

    await tester.tap(find.text(l10n.commonRetry));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('Apps load error shows a retry action instead of an empty list',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final native = _FailingAppsNativeService();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        nativeFocusServiceProvider.overrideWith((ref) => native),
        appRepositoryProvider.overrideWith((ref) => AppRepository(prefs)),
      ],
      child: _app(const AppsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(find.text(l10n.appsErrorDescription), findsOneWidget);
    expect(find.text(l10n.appsEmptyTitle), findsNothing);
    expect(native.installedCalls, 1);

    await tester.tap(find.text(l10n.commonRetry));
    await tester.pumpAndSettle();
    expect(native.installedCalls, 2);
    expect(find.text(l10n.appsErrorDescription), findsOneWidget);
  });

  testWidgets('Statistics empty state shows title, description and CTA',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final controller = await _buildController(prefs, _FakeNativeService());

    await tester.pumpWidget(ProviderScope(
      overrides: [
        focusSessionControllerProvider.overrideWith((ref) => controller),
        statisticsProvider.overrideWith((ref) async =>
            computeStatistics(const <FocusSession>[], 0, const [])),
      ],
      child: _app(const StatisticsPage(), l10n),
    ));
    await tester.pumpAndSettle();

    expect(find.text(l10n.statsEmptyTodayTitle), findsOneWidget);
    expect(find.text(l10n.statsEmptyTodayDescription), findsOneWidget);
    expect(find.text(l10n.statsEmptyTodayCta), findsOneWidget);
  });
}
