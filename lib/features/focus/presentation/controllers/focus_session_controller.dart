import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focuslock/core/utils/score_calculator.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session_state.dart';
import 'package:focuslock/features/focus/domain/entities/state_machine.dart';
import 'package:focuslock/features/focus/domain/usecases/pomodoro_engine.dart';
import 'package:focuslock/features/settings/data/repositories/settings_repository.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/core/services/native_focus_service.dart';
import 'package:focuslock/core/services/active_run_store.dart';
import 'package:focuslock/features/focus/data/repositories/focus_session_repository.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/l10n/l10n_access.dart';

class FocusSessionController extends StateNotifier<FocusSessionState?> {
  final PomodoroEngine _engine;
  final SettingsRepository _settings;
  final AppRepository _appRepository;
  final NativeFocusService _nativeService;
  final FocusSessionRepository _sessionRepository;
  final ActiveRunStore _runStore;

  /// Se invoca después de escribir en la BD, para que los providers de
  /// historial/estadísticas se recalculen con datos ya persistidos.
  final void Function()? _onSessionPersisted;

  StreamSubscription<FocusSessionState>? _stateSubscription;

  bool _sessionSaved = false;
  bool _completing = false;
  int? _persistedRowId;

  /// Último minuto mostrado en la notificación, para refrescarla solo
  /// cuando cambia (no cada segundo).
  int? _lastNotifiedMinute;

  /// True cuando el usuario salta el descanso a mano: en ese caso no se
  /// avisa "vuelve a enfocar", porque ya está mirando la pantalla.
  bool _skippingBreak = false;

  FocusSessionController(
    this._engine,
    this._settings,
    this._appRepository,
    this._nativeService,
    this._sessionRepository,
    this._runStore, {
    void Function()? onSessionPersisted,
  })  : _onSessionPersisted = onSessionPersisted,
        super(null) {
    _stateSubscription = _engine.stateStream.listen((sessionState) {
      if (!mounted) return;

      final previous = state;
      _detectAlerts(previous, sessionState);
      _detectSessionCompletion(previous, sessionState);
      state = sessionState;

      if (!sessionState.session.isActive) return;

      final phaseChanged = previous != null &&
          (previous.isBreak != sessionState.isBreak ||
              previous.isPaused != sessionState.isPaused);
      final minutes = _minutesOf(sessionState);

      if (phaseChanged) {
        _writeRunSnapshot();
        _lastNotifiedMinute = minutes;
        _refreshNotification(sessionState);
      } else if (!sessionState.isPaused && minutes != _lastNotifiedMinute) {
        // La notificación mostraba minutos congelados: se refresca al
        // cambiar el minuto restante.
        _lastNotifiedMinute = minutes;
        _refreshNotification(sessionState);
      }
    });
  }

  /// Minutos restantes de la fase actual, redondeados hacia arriba.
  int _minutesOf(FocusSessionState s) {
    final d = s.isBreak ? s.breakRemaining : s.remaining;
    return (d.inSeconds + 59) ~/ 60;
  }

  void _detectAlerts(FocusSessionState? previous, FocusSessionState next) {
    if (previous == null) return;

    final sessionJustCompleted =
        previous.session.status != SessionStatus.completed &&
            next.session.status == SessionStatus.completed;
    final focusJustEnded = !previous.isBreak && next.isBreak;
    final breakJustEnded = previous.isBreak && !next.isBreak;

    if (sessionJustCompleted) {
      // The final cycle's completeBreak() routes to complete() instead of a
      // break end, so clear the flag here or it would swallow the next
      // break-end alert.
      _skippingBreak = false;
      _playAlert(_l10n?.completionTitleCompleted ?? 'Session complete');
    } else if (focusJustEnded) {
      _playAlert(_l10n?.focusBreakTitle ?? 'Break');
    } else if (breakJustEnded) {
      if (_skippingBreak) {
        _skippingBreak = false;
      } else {
        _playAlert(_l10n?.focusResume ?? 'Resume focus');
      }
    }
  }

  void _detectSessionCompletion(
      FocusSessionState? previous, FocusSessionState next) {
    if (_sessionSaved) return;

    // previous puede ser null: si el tiempo expiró con la app cerrada, el
    // engine completa la sesión durante la restauración, antes de que el
    // controller tenga estado previo.
    final justCompleted = next.session.status == SessionStatus.completed &&
        previous?.session.status != SessionStatus.completed;

    if (justCompleted) {
      _sessionSaved = true;
      completeSession();
    }
  }

  void _playAlert(String body) {
    _nativeService
        .playAlert(
          title: _l10n?.app_name ?? 'FocusLock',
          body: body,
          soundEnabled: _settings.soundEnabled,
          vibrationEnabled: _settings.vibrationEnabled,
        )
        .catchError((_) {});
  }

  AppLocalizations? get _l10n => activeAppLocalizations.value;

  bool get _isStrictMode => _settings.enforcementLevel == 'strict';

  String _notificationTitle() {
    return _l10n?.notificationSessionActiveTitle ?? 'Focus Session Active';
  }

  String _notificationRecoveringBody(String task, int minutes) {
    return _l10n?.notificationSessionRecoveringBody(task, minutes) ??
        '$task - $minutes minutes remaining';
  }

  /// Keeps the foreground notification in sync with the live phase (focus,
  /// break, paused) so the status bar always shows the real remaining time.
  void _refreshNotification(FocusSessionState sessionState) {
    final body = _notificationRecoveringBody(
      sessionState.session.task,
      _minutesOf(sessionState),
    );
    _nativeService
        .updateNotification(_notificationTitle(), body)
        .catchError((_) {});
  }

  void prepareSession(String task, {int? durationMinutes}) {
    // Nunca pisar una sesión en curso (p. ej. desde un CTA secundario).
    if (state?.session.isActive ?? false) return;

    _sessionSaved = false;
    _completing = false;
    _persistedRowId = null;
    _skippingBreak = false;
    _lastNotifiedMinute = null;
    _runStore.clear();
    final session = FocusSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      task: task,
      startedAt: DateTime.now(),
      plannedDuration:
          Duration(minutes: durationMinutes ?? _settings.focusDuration),
      cycles: _settings.cycles,
      status: SessionStatus.preparing,
    );

    state = FocusSessionState(
      session: session,
      remaining: session.plannedDuration,
    );
  }

  void startSession() async {
    if (state == null) return;

    final session = state!.session;
    _engine.setBreakDurations(_settings.shortBreak, _settings.longBreak);
    _engine.startSession(session);

    try {
      await _persistActiveSession();
    } catch (e) {
      // Ignore persistence errors - session still runs in memory
    }

    _writeRunSnapshot();

    try {
      final blockedApps = _appRepository.getActiveBlockedPackages();
      // Strict sessions never allow bypassing the block at the OS level.
      await _nativeService.startBlocking(blockedApps,
          allowEmergencyExit: !_isStrictMode && _settings.allowEmergencyExit);

      await _nativeService.startForegroundService(
        _notificationTitle(),
        _notificationRecoveringBody(
          session.task,
          _minutesOf(state!),
        ),
      );
      _lastNotifiedMinute = _minutesOf(state!);
    } catch (e) {
      // Native service calls failed - session still runs but without blocking
    }
  }

  Future<void> _persistActiveSession() async {
    final engineState = _engine.currentState;
    if (engineState == null) return;

    await _sessionRepository.invalidateActiveSessions();

    final session = engineState.session.copyWith(
      status: SessionStatus.running,
    );
    _persistedRowId = await _sessionRepository.saveSession(session);
  }

  void pause() {
    _engine.pause();
    _writeRunSnapshot();
  }

  void resume() {
    _engine.resume();
    _writeRunSnapshot();
  }

  Future<void> cancel() async {
    try {
      _engine.cancel();
    } on InvalidStateTransition {
      // The session already reached a terminal state (e.g. it completed
      // while the user had the abandon sheet open). Cleanup below must run
      // regardless so no stale snapshot or native blocking survives.
    }
    _runStore.clear();
    try {
      await _nativeService.stopBlocking();
      await _nativeService.stopForegroundService();
    } catch (e) {
      // Ignore native service errors on cleanup
    }
    try {
      final status = _engine.currentState?.session.status;
      if (status == SessionStatus.cancelled) {
        await _saveSession(SessionStatus.cancelled);
      }
    } catch (e) {
      // Ignore session persistence errors so cancellation never crashes the UI
    }
  }

  Future<void> completeSession() async {
    if (_completing) return;
    _completing = true;
    try {
      try {
        final current = _engine.currentState;
        if (current == null ||
            current.session.status != SessionStatus.completed) {
          _engine.complete();
        }
        _runStore.clear();
        try {
          await _nativeService.stopBlocking();
          await _nativeService.stopForegroundService();
        } catch (e) {
          // Ignore native service errors on cleanup
        }
        await _saveSession(SessionStatus.completed);
      } catch (e) {
        // Ignore session persistence errors so completion never crashes the UI
      }
    } finally {
      _completing = false;
    }
  }

  Future<void> _saveSession(SessionStatus finalStatus) async {
    final engineState = _engine.currentState;
    if (engineState == null) return;

    final session = engineState.session;
    // The engine already stores focused-only time (excluding pauses and
    // breaks) in actualDuration on complete/cancel; reuse it so the score is
    // computed on the same value that gets persisted.
    final focusedDuration = Duration(seconds: _engine.actualElapsedSeconds);
    final score = ScoreCalculator.calculateSessionScore(
      completed: finalStatus == SessionStatus.completed,
      cyclesCompleted: session.completedCycles,
      actualDuration: focusedDuration,
      interruptionCount: session.interruptionCount,
      blockedAttemptCount: session.blockedAttemptCount,
    );

    final completedSession = session.copyWith(
      endedAt: DateTime.now(),
      status: finalStatus,
      actualDuration: focusedDuration,
      score: score,
    );

    if (_persistedRowId != null) {
      await _sessionRepository.updateSession(completedSession,
          rowId: _persistedRowId);
      _persistedRowId = null;
    } else {
      await _sessionRepository.saveSession(completedSession);
    }

    // Ya está en la BD: ahora sí se pueden refrescar streak y estadísticas.
    _onSessionPersisted?.call();
  }

  void onBlockedAppAttempted(String packageName) {
    if (state == null) return;
    _engine.recordBlockedAttempt();
    _persistBlockedAttempts();
  }

  /// Persists the blocked-attempt counter immediately so attempts survive a
  /// process kill instead of only being written when the session ends.
  Future<void> _persistBlockedAttempts() async {
    final rowId = _persistedRowId;
    final engineState = _engine.currentState;
    if (rowId == null || engineState == null) return;
    try {
      await _sessionRepository.updateSession(
        engineState.session.copyWith(status: SessionStatus.running),
        rowId: rowId,
      );
    } catch (e) {
      // Best effort: the counter is also saved on session completion.
    }
  }

  int calculateScore() {
    if (state == null) return 0;

    final session = state!.session;
    return ScoreCalculator.calculateSessionScore(
      completed: session.isCompleted,
      cyclesCompleted: session.completedCycles,
      actualDuration: session.actualDuration,
      interruptionCount: session.interruptionCount,
      blockedAttemptCount: session.blockedAttemptCount,
    );
  }

  void recoverSession() async {
    if (state == null) return;

    if (state!.session.isActive) {
      try {
        // Same rule as startSession/restoreActiveSession: strict sessions
        // never allow bypassing the block, regardless of the stored setting.
        await _nativeService.startBlocking(
            _appRepository.getActiveBlockedPackages(),
            allowEmergencyExit: !_isStrictMode && _settings.allowEmergencyExit);
        await _nativeService.startForegroundService(
          _notificationTitle(),
          _notificationRecoveringBody(
            state!.session.task,
            _minutesOf(state!),
          ),
        );
      } catch (e) {
        // Ignore native service errors on recovery
      }
    }
  }

  /// Seeds the controller from a persisted active session after a cold start:
  /// re-hydrates the engine countdown (so the clock keeps ticking and the
  /// pause/resume buttons work) and re-engages the native blocking.
  Future<void> restoreActiveSession(FocusSession session) async {
    if (_engine.currentState != null) return;

    _sessionSaved = false;
    _persistedRowId = int.tryParse(session.id);

    _engine.setBreakDurations(_settings.shortBreak, _settings.longBreak);

    final snapshot = _runStore.read();
    if (snapshot != null) {
      _engine.restoreRun(session, snapshot);
    } else {
      _engine.restoreSession(session);
    }

    // Si el tiempo expiró mientras la app estaba cerrada, el listener ya
    // se encarga de guardar la sesión: no reactivar el bloqueo.
    if (_engine.currentState?.session.isCompleted ?? false) return;

    _writeRunSnapshot();

    try {
      await _nativeService.startBlocking(
        _appRepository.getActiveBlockedPackages(),
        allowEmergencyExit: !_isStrictMode && _settings.allowEmergencyExit,
      );

      final engineState = _engine.currentState;
      await _nativeService.startForegroundService(
        _notificationTitle(),
        _notificationRecoveringBody(
          session.task,
          engineState != null
              ? _minutesOf(engineState)
              : session.plannedDuration.inMinutes,
        ),
      );
    } catch (e) {
      // Native service calls failed - the in-app session still runs
    }
  }

  /// Writes the current live phase of the running session so it can be
  /// resumed precisely if the process gets killed.
  void _writeRunSnapshot() {
    final engineState = _engine.currentState;
    if (engineState == null) return;

    if (!engineState.session.isActive) {
      _runStore.clear();
      return;
    }

    final now = DateTime.now();
    final snapshot = FocusRunSnapshot(
      isOnBreak: engineState.isBreak,
      cycle: engineState.currentCycle,
      breakTotal: engineState.isBreak ? engineState.breakTotal : Duration.zero,
      totalPausedDuration: _engine.totalPausedDuration,
      totalBreakDuration: _engine.completedBreakDuration,
      focusEndAt: !engineState.isBreak && !engineState.isPaused
          ? now.add(engineState.remaining)
          : null,
      breakEndAt: engineState.isBreak && !engineState.isPaused
          ? now.add(engineState.breakRemaining)
          : null,
      pausedRemaining: engineState.isPaused
          ? (engineState.isBreak
              ? engineState.breakRemaining
              : engineState.remaining)
          : null,
      pausedAt: engineState.isPaused ? now : null,
    );
    _runStore.save(snapshot);
  }

  /// Salto manual del descanso (botón "Saltar descanso").
  void completeBreak() {
    _skippingBreak = true;
    _engine.completeBreak();
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _engine.dispose();
    super.dispose();
  }
}