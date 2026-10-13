import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:focuslock/core/database/app_database.dart' hide FocusSession;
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

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

final nativeFocusServiceProvider =
    Provider<NativeFocusService>((ref) => NativeFocusService());

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  // We can't use ref.watch here for async, so we'll use a different approach
  throw UnimplementedError(
      'SettingsRepository requires SharedPreferences to be initialized first');
});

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

final focusSessionControllerProvider =
    StateNotifierProvider<FocusSessionController, FocusSessionState?>((ref) {
  return FocusSessionController(
    ref.watch(pomodoroEngineProvider),
    ref.watch(settingsRepositoryProvider),
    ref.watch(appRepositoryProvider),
    ref.watch(nativeFocusServiceProvider),
    ref.watch(focusSessionRepositoryProvider),
    ref.watch(activeRunStoreProvider),
    onSessionPersisted: () =>
        ref.read(sessionsRevisionProvider.notifier).state++,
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

// Provider for onboarding status - uses the future from sharedPreferencesProvider
final hasCompletedOnboardingProvider = FutureProvider<bool>((ref) async {
  final prefs = await ref.watch(sharedPreferencesProvider.future);
  return prefs.getBool('hasCompletedOnboarding') ?? false;
});