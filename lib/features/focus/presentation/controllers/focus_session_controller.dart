import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:focuslock/core/utils/score_calculator.dart';
import 'package:focuslock/core/models/app_models.dart';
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

  /// Se invoca cuando cambia el estado efectivo de bloqueo o el último error
  /// del camino de bloqueo, para que la UI reaccione (ADR-002/ADR-005).
  final void Function(BlockingStatus status, String? error)? _onBlockingChanged;

  /// Se invoca cuando falla la alerta local, para que la UI avise que la
  /// notificación no se publicó (REQ-BLK-29).
  final void Function(bool notificationsEnabled)? _onAlertFailed;

  StreamSubscription<FocusSessionState>? _stateSubscription;

  bool _sessionSaved = false;
  bool _completing = false;
  int? _persistedRowId;

  /// Session whose blocking was already re-engaged by recoverSession, so a
  /// remount of FocusPage does not re-arm it again (REQ-LIFE-15).
  String? _recoveredSessionId;

  /// Último minuto mostrado en la notificación, para refrescarla solo
  /// cuando cambia (no cada segundo).
  int? _lastNotifiedMinute;

  /// True cuando el usuario salta el descanso a mano: en ese caso no se
  /// avisa "vuelve a enfocar", porque ya está mirando la pantalla.
  bool _skippingBreak = false;

  /// Último error del camino de bloqueo. Null cuando el último armado o
  /// liberación salió bien. La UI lo usa para no afirmar bloqueo (ADR-005).
  String? _blockingError;
  String? get blockingError => _blockingError;

  /// Estado efectivo reportado por el lado nativo. Null hasta la primera
  /// consulta.
  BlockingStatus? _blockingStatus;
  BlockingStatus? get blockingStatus => _blockingStatus;

  void _emitBlocking() {
    _onBlockingChanged?.call(
      _blockingStatus ?? BlockingStatus.unknown,
      _blockingError,
    );
  }

  FocusSessionController(
    this._engine,
    this._settings,
    this._appRepository,
    this._nativeService,
    this._sessionRepository,
    this._runStore, {
    void Function()? onSessionPersisted,
    void Function(BlockingStatus status, String? error)? onBlockingChanged,
    void Function(bool notificationsEnabled)? onAlertFailed,
  })  : _onSessionPersisted = onSessionPersisted,
        _onBlockingChanged = onBlockingChanged,
        _onAlertFailed = onAlertFailed,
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
        // Keep the DB row in sync with the engine: pause/resume and the
        // focus/break switch must not leave `status` stale (REQ-LIFE-03).
        _persistLiveState();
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
      completeSession();
    }
  }

  /// Dispara la alerta local. Un fallo no se traga: deja el permiso de
  /// notificaciones como falso para que la UI avise que la alerta no se
  /// publicó (REQ-BLK-21 / REQ-BLK-29).
  void _playAlert(String body) {
    _nativeService
        .playAlert(
          title: _l10n?.app_name ?? 'FocusLock',
          body: body,
          soundEnabled: _settings.soundEnabled,
          vibrationEnabled: _settings.vibrationEnabled,
        )
        .catchError((_) {
      _onAlertFailed?.call(false);
    });
  }

  /// Localized strings for the notification and alerts. Before the widget
  /// tree mounts (cold start), fall back to the device locale instead of
  /// English so the copy is consistent (REQ-LIFE-18).
  AppLocalizations? get _l10n {
    final active = activeAppLocalizations.value;
    if (active != null) return active;
    try {
      return lookupAppLocalizations(
        WidgetsBinding.instance.platformDispatcher.locale,
      );
    } catch (_) {
      return null;
    }
  }

  /// Strictness comes from the running session, not from the global setting:
  /// changing the mode in Settings must not weaken a strict session that is
  /// already running (ADR-003). Falls back to the setting before a session
  /// exists.
  bool get _isStrictMode {
    final session = state?.session;
    if (session != null) return session.isStrict;
    return _settings.enforcementLevel == 'strict';
  }

  String _notificationTitle() {
    return _l10n?.notificationSessionActiveTitle ?? 'Focus Session Active';
  }

  String _notificationRecoveringBody(String task, int minutes) {
    return _l10n?.notificationSessionRecoveringBody(task, minutes) ??
        '$task - $minutes minutes remaining';
  }

  /// Keeps the foreground notification in sync with the live phase (focus,
  /// break, paused) so the status bar always shows the real remaining time.
  /// Also persists the end of the active phase so a START_STICKY restart can
  /// recompute the remaining time instead of showing a stale copy
  /// (REQ-BLK-32).
  void _refreshNotification(FocusSessionState sessionState) {
    final body = _notificationRecoveringBody(
      sessionState.session.task,
      _minutesOf(sessionState),
    );
    final phaseEndAtMs = sessionState.isPaused
        ? null
        : DateTime.now().add(_phaseRemaining(sessionState)).millisecondsSinceEpoch;
    _nativeService
        .updateNotification(_notificationTitle(), body,
            phaseEndAtMs: phaseEndAtMs)
        .catchError((_) {});
  }

  Duration _phaseRemaining(FocusSessionState s) =>
      s.isBreak ? s.breakRemaining : s.remaining;

  void prepareSession(String task, {int? durationMinutes}) {
    // Nunca pisar una sesión en curso (p. ej. desde un CTA secundario).
    if (state?.session.isActive ?? false) return;

    _sessionSaved = false;
    _completing = false;
    _persistedRowId = null;
    _skippingBreak = false;
    _lastNotifiedMinute = null;
    _blockingError = null;
    _blockingStatus = null;
    _runStore.clear();
    final session = FocusSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      task: task,
      startedAt: DateTime.now(),
      plannedDuration:
          Duration(minutes: durationMinutes ?? _settings.focusDuration),
      cycles: _settings.cycles,
      status: SessionStatus.preparing,
      // Snapshot the mode: the session keeps it even if the global setting
      // changes while it runs (ADR-003).
      enforcementLevel: _settings.enforcementLevel,
    );

    state = FocusSessionState(
      session: session,
      remaining: session.plannedDuration,
    );
  }

  Future<void> startSession() async {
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

    await _armBlocking(session);

    // Strict mode promises real blocking. If the arm failed or the service is
    // not bound, do not leave a strict session running unblocked: abort it
    // and surface the error so the user can fix the permission.
    if (_isStrictMode && !(_blockingStatus?.effective ?? false)) {
      final error = _blockingError ?? 'blocking not effective';
      await cancel();
      // cancel() disarms and clears the error; restore it so the UI can send
      // the user to the permissions gate instead of a dead timer.
      _blockingError = error;
      _emitBlocking();
    }
  }

  /// Arms native blocking and records the outcome. Never swallows an error:
  /// the UI reads [blockingError] / [blockingStatus] to decide whether it may
  /// claim the phone is locked down (ADR-005).
  Future<void> _armBlocking(FocusSession session) async {
    try {
      final blockedApps = _appRepository.getActiveBlockedPackages();
      // Persist the end of the active phase at arm time so a kill right after
      // arming still lets the FGS recompute the remaining minutes
      // (REQ-BLK-03 / REQ-BLK-38).
      final phaseEndAtMs =
          state == null || state!.isPaused
              ? null
              : DateTime.now()
                  .add(_phaseRemaining(state!))
                  .millisecondsSinceEpoch;
      // Strict sessions never allow bypassing the block at the OS level.
      await _nativeService.startBlocking(
        blockedApps,
        allowEmergencyExit: !_isStrictMode && _settings.allowEmergencyExit,
        sessionId: session.id,
        task: session.task,
        phaseEndAtMs: phaseEndAtMs,
      );
      _blockingError = null;
      await _refreshBlockingStatus();

      // Android binds the accessibility service asynchronously after it is
      // enabled. Give it a short moment to connect so a session started right
      // after granting the permission is not aborted on a bind delay. This is
      // an internal retry, not a user-facing wait.
      for (var i = 0; i < 5 && !(_blockingStatus?.serviceBound ?? false); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await _refreshBlockingStatus();
      }

      await _nativeService.startForegroundService(
        _notificationTitle(),
        _notificationRecoveringBody(
          session.task,
          _minutesOf(state!),
        ),
      );
      _lastNotifiedMinute = _minutesOf(state!);
    } catch (_) {
      _blockingError = 'blocking_error';
      _blockingStatus = BlockingStatus.unknown;
    }
    _emitBlocking();
  }

  Future<void> _refreshBlockingStatus() async {
    try {
      _blockingStatus = await _nativeService.getBlockingStatus();
    } catch (_) {
      _blockingStatus = BlockingStatus.unknown;
    }
  }

  /// Re-reads the effective blocking state (used when the app resumes or the
  /// user returns from system settings).
  Future<void> refreshBlockingStatus() async {
    await _refreshBlockingStatus();
    _emitBlocking();
  }

  /// Re-arms native blocking with the current blocked-app list. Called when
  /// the user edits the list while a session is active: the native side keeps
  /// the package set it was armed with, so a toggle would otherwise not take
  /// effect until the next session.
  Future<void> rearmBlocking() async {
    if (state == null || !state!.session.isActive) return;
    await _armBlocking(state!.session);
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
    // Strict mode runs to the end: no pausing (ADR-004).
    if (_isStrictMode) return;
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
    await _disarmBlocking();
    try {
      final status = _engine.currentState?.session.status;
      if (status == SessionStatus.cancelled) {
        await _saveSession(SessionStatus.cancelled);
      }
    } catch (e) {
      // Ignore session persistence errors so cancellation never crashes the UI
    }
  }

  /// Releases native blocking and the foreground service. Errors are kept in
  /// [blockingError] instead of being swallowed.
  Future<void> _disarmBlocking() async {
    try {
      await _nativeService.stopBlocking();
      await _nativeService.stopForegroundService();
      _blockingError = null;
      await _refreshBlockingStatus();
    } catch (_) {
      _blockingError = 'blocking_error';
    }
    _emitBlocking();
  }

  Future<void> completeSession() async {
    if (_completing) return;
    _completing = true;
    try {
      final current = _engine.currentState;
      if (current == null ||
          current.session.status != SessionStatus.completed) {
        _engine.complete();
      }
      _runStore.clear();
      await _disarmBlocking();
      await _saveSession(SessionStatus.completed);
      // Only after the row is actually persisted: marking it earlier lost
      // the session silently when the write failed (REQ-LIFE-14).
      _sessionSaved = true;
    } catch (e) {
      // Leave _sessionSaved false so the next tick retries the save instead
      // of dropping the session.
      _blockingError = 'session_save_failed';
      _emitBlocking();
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
    _persistLiveState();
  }

  /// Cuenta las intercepciones pendientes que el nativo acumuló. Un slot
  /// único perdía los intentos rápidos (REQ-BLK-35).
  Future<void> onBlockedAppAttempts(int count) async {
    if (state == null || count <= 0) return;
    for (var i = 0; i < count; i++) {
      _engine.recordBlockedAttempt();
    }
    await _persistLiveState();
  }

  /// Persists the engine's live state (status + counters) immediately so a
  /// pause/resume or a blocked attempt survives a process kill instead of
  /// only being written when the session ends. Keeps the real status:
  /// overwriting `paused` with `running` desynced the DB (REQ-LIFE-03).
  Future<void> _persistLiveState() async {
    final rowId = _persistedRowId;
    final engineState = _engine.currentState;
    if (rowId == null || engineState == null) return;
    try {
      await _sessionRepository.updateSession(
        engineState.session,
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

  /// Re-engages blocking for an already-running session. Idempotent per
  /// session: a remount of FocusPage must not re-arm the block or restart
  /// the foreground service on every rebuild (REQ-LIFE-15).
  void recoverSession() async {
    if (state == null) return;
    if (!state!.session.isActive) return;

    final sessionId = state!.session.id;
    if (_recoveredSessionId == sessionId) return;
    _recoveredSessionId = sessionId;

    await _armBlocking(state!.session);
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
    // A partial snapshot is rejected by the engine; fall back to the
    // wall-clock restore instead of completing the session by accident
    // (REQ-LIFE-06).
    final restored = snapshot != null && _engine.restoreRun(session, snapshot);
    if (!restored) {
      _engine.restoreSession(session);
    }

    // Si el tiempo expiró mientras la app estaba cerrada, el listener ya
    // se encarga de guardar la sesión: no reactivar el bloqueo.
    if (_engine.currentState?.session.isCompleted ?? false) return;

    _writeRunSnapshot();

    await _armBlocking(session);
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