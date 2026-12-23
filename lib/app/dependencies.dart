import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focuslock/core/database/app_database.dart' hide FocusSession;
import 'package:focuslock/core/models/app_models.dart';
import 'package:focuslock/core/services/native_focus_service.dart';
import 'package:focuslock/core/services/active_run_store.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:focuslock/features/focus/data/repositories/focus_session_repository.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session_state.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/features/focus/domain/usecases/pomodoro_engine.dart';
import 'package:focuslock/features/focus/domain/usecases/home_dashboard_data.dart';
import 'package:focuslock/features/focus/presentation/controllers/focus_session_controller.dart';
import 'package:focuslock/features/statistics/domain/usecases/statistics_usecase.dart';

// Re-export the view-models that screens consume so feature pages keep a
// single import while the logic lives in the domain layer.
export 'package:focuslock/features/focus/domain/usecases/home_dashboard_data.dart';
export 'package:focuslock/features/statistics/domain/usecases/statistics_usecase.dart';

final sharedPreferencesProvider =
    FutureProvider<SharedPreferences>((ref) async {
  return await SharedPreferences.getInstance();
});

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final nativeFocusServiceProvider =
    Provider<NativeFocusService>((ref) => NativeFocusService());

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  throw UnimplementedError(
      'SettingsRepository requires SharedPreferences to be initialized first');
});

/// Modo de cumplimiento actual ('normal' | 'strict'). Es reactivo para que
/// Ajustes se actualice cuando se cambia desde la pre-sesión.
final enforcementLevelProvider = StateProvider<String>(
  (ref) => ref.read(settingsRepositoryProvider).enforcementLevel,
);

final focusSessionRepositoryProvider = Provider<FocusSessionRepository>((ref) {
  final database = ref.watch(databaseProvider);
  return FocusSessionRepository(database);
});

final appRepositoryProvider = Provider<AppRepository>((ref) {
  throw UnimplementedError(
      'AppRepository requires SharedPreferences to be initialized first');
});

final activeRunStoreProvider = Provider<ActiveRunStore>((ref) {
  throw UnimplementedError(
      'ActiveRunStore requires SharedPreferences to be initialized first');
});

final pomodoroEngineProvider =
    Provider<PomodoroEngine>((ref) => PomodoroEngine());

/// Se incrementa cada vez que el historial cambia en la BD (sesión guardada
/// o historial borrado). Los providers de datos lo observan para recalcularse
/// solo cuando la BD ya tiene los datos nuevos.
final sessionsRevisionProvider = StateProvider<int>((ref) => 0);

/// Las dependencias son estables, así que se leen con `ref.read`: con
/// `ref.watch`, cualquier invalidación recrearía el controller y se perdería
/// la sesión en curso.
final focusSessionControllerProvider =
    StateNotifierProvider<FocusSessionController, FocusSessionState?>((ref) {
  return FocusSessionController(
    ref.read(pomodoroEngineProvider),
    ref.read(settingsRepositoryProvider),
    ref.read(appRepositoryProvider),
    ref.read(nativeFocusServiceProvider),
    ref.read(focusSessionRepositoryProvider),
    ref.read(activeRunStoreProvider),
    onSessionPersisted: () =>
        ref.read(sessionsRevisionProvider.notifier).state++,
    onBlockingChanged: (status, error) {
      ref.read(blockingStatusProvider.notifier).state = status;
      ref.read(blockingErrorProvider.notifier).state = error;
    },
  );
});

final totalFocusTimeProvider = FutureProvider<Duration>((ref) async {
  ref.watch(sessionsRevisionProvider);
  final repository = ref.watch(focusSessionRepositoryProvider);
  return repository.getTotalFocusTime();
});

final currentStreakProvider = FutureProvider<int>((ref) async {
  ref.watch(sessionsRevisionProvider);
  final repository = ref.watch(focusSessionRepositoryProvider);
  return repository.getCurrentStreak();
});

final completedSessionsCountProvider = FutureProvider<int>((ref) async {
  ref.watch(sessionsRevisionProvider);
  final repository = ref.watch(focusSessionRepositoryProvider);
  return repository.getCompletedCount();
});

final homeDashboardProvider = FutureProvider<HomeDashboardData>((ref) async {
  ref.watch(sessionsRevisionProvider);
  final repository = ref.watch(focusSessionRepositoryProvider);
  final completed = await repository.getCompletedSessions();
  return HomeDashboardData.fromSessions(completed);
});

final statisticsProvider = FutureProvider<StatisticsData>((ref) async {
  ref.watch(sessionsRevisionProvider);
  final sessionRepository = ref.watch(focusSessionRepositoryProvider);
  final sessions = await sessionRepository.getAllSessions();
  final currentStreak = await sessionRepository.getCurrentStreak();
  final apps = ref.watch(appRepositoryProvider).getBlockedApps();
  return computeStatistics(sessions, currentStreak, apps);
});

/// Latest blocked-app attempt reported by the native bridge, used by the
/// blocked-app intervention page.
final blockedAppAttemptProvider = StateProvider<String?>((ref) => null);

/// Emite cuando Android abre la app por una intercepción. La UI lo escucha
/// para abrir la página de intervención sea cual sea la ruta activa
/// (REQ-BLK-34).
final blockedInterceptionProvider = StreamProvider<int>((ref) {
  return NativeFocusService.blockedInterceptions;
});

/// Effective blocking state reported by the native side (ADR-002).
/// The controller updates it after every arm/disarm and on resume; the UI
/// reads it to decide whether it may claim the phone is locked down.
final blockingStatusProvider =
    StateProvider<BlockingStatus>((ref) => BlockingStatus.unknown);

/// Last error from the blocking path (ADR-005). Null when the last arm or
/// disarm succeeded. The UI shows it instead of claiming blocking.
final blockingErrorProvider = StateProvider<String?>((ref) => null);

/// True when the notification permission is granted (API 33+). The session
/// still blocks without it; the UI only warns that the status notification
/// will not be shown (REQ-BLK-29 / REQ-PERM-09).
final notificationsEnabledProvider = StateProvider<bool>((ref) => true);

// Provider for onboarding status - uses the future from sharedPreferencesProvider
final hasCompletedOnboardingProvider = FutureProvider<bool>((ref) async {
  final prefs = await ref.watch(sharedPreferencesProvider.future);
  return prefs.getBool('hasCompletedOnboarding') ?? false;
});