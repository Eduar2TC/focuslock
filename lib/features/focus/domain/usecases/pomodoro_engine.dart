import 'dart:async';
import 'package:focuslock/core/constants/app_constants.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session_state.dart';
import 'package:focuslock/features/focus/domain/entities/state_machine.dart';

/// Externalized snapshot of a live focus run, used to resume the countdown
/// precisely after the app process was killed (including mid-cycle and
/// mid-break states).
class FocusRunSnapshot {
  const FocusRunSnapshot({
    required this.isOnBreak,
    required this.cycle,
    this.breakTotal = Duration.zero,
    this.focusEndAt,
    this.breakEndAt,
    this.pausedRemaining,
    this.pausedAt,
    this.totalPausedDuration = Duration.zero,
    this.totalBreakDuration = Duration.zero,
  });

  static const key = 'activeRunSnapshot';

  final bool isOnBreak;
  final int cycle;
  final Duration breakTotal;
  final DateTime? focusEndAt;
  final DateTime? breakEndAt;
  final Duration? pausedRemaining;
  final DateTime? pausedAt;
  final Duration totalPausedDuration;

  /// Break time already spent in finished breaks, so focused-time accounting
  /// survives a process kill.
  final Duration totalBreakDuration;

  bool get isPaused => pausedAt != null || pausedRemaining != null;

  Map<String, dynamic> toJson() => {
        'isOnBreak': isOnBreak,
        'cycle': cycle,
        'breakTotalSeconds': breakTotal.inSeconds,
        'focusEndAt': focusEndAt?.toIso8601String(),
        'breakEndAt': breakEndAt?.toIso8601String(),
        'pausedRemainingSeconds': pausedRemaining?.inSeconds,
        'pausedAt': pausedAt?.toIso8601String(),
        'totalPausedSeconds': totalPausedDuration.inSeconds,
        'totalBreakSeconds': totalBreakDuration.inSeconds,
      };

  factory FocusRunSnapshot.fromJson(Map<String, dynamic> json) {
    return FocusRunSnapshot(
      isOnBreak: json['isOnBreak'] as bool? ?? false,
      cycle: json['cycle'] as int? ?? 1,
      breakTotal: Duration(seconds: json['breakTotalSeconds'] as int? ?? 0),
      focusEndAt: json['focusEndAt'] != null
          ? DateTime.tryParse(json['focusEndAt'] as String)
          : null,
      breakEndAt: json['breakEndAt'] != null
          ? DateTime.tryParse(json['breakEndAt'] as String)
          : null,
      pausedRemaining: json['pausedRemainingSeconds'] != null
          ? Duration(seconds: json['pausedRemainingSeconds'] as int)
          : null,
      pausedAt: json['pausedAt'] != null
          ? DateTime.tryParse(json['pausedAt'] as String)
          : null,
      totalPausedDuration:
          Duration(seconds: json['totalPausedSeconds'] as int? ?? 0),
      totalBreakDuration:
          Duration(seconds: json['totalBreakSeconds'] as int? ?? 0),
    );
  }
}

class PomodoroEngine {
  final FocusSessionStateMachine _stateMachine = FocusSessionStateMachine();
  Timer? _timer;
  Timer? _breakTimer;

  final StreamController<FocusSessionState> _stateController =
      StreamController<FocusSessionState>.broadcast();
  Stream<FocusSessionState> get stateStream => _stateController.stream;

  FocusSessionState? _currentState;
  FocusSessionState? get currentState => _currentState;

  DateTime? _endTimestamp;
  DateTime? _breakEndTimestamp;
  DateTime? _sessionStartTime;

  int _shortBreakMinutes = 5;
  int _longBreakMinutes = 15;

  FocusSession _session = FocusSession(
    id: '',
    task: '',
    startedAt: DateTime.now(),
    plannedDuration: Duration(minutes: 25),
  );

  Duration _totalPausedDuration = Duration.zero;
  DateTime? _pauseStartTime;

  /// Break time already spent in *finished* breaks. The break currently in
  /// progress is accounted live via [_currentBreakAccrued] so pause/resume
  /// and process-kill restores need no extra bookkeeping.
  Duration _completedBreakDuration = Duration.zero;

  Duration get totalPausedDuration => _totalPausedDuration;

  /// Break time spent in *finished* breaks only, excluding the break
  /// currently in progress. This is what gets persisted in the run snapshot:
  /// on restore the in-progress break is recomputed from breakTotal minus
  /// the remaining time, so including it here would double-count.
  Duration get completedBreakDuration => _completedBreakDuration;

  /// Break time spent so far, including the break currently in progress.
  Duration get totalBreakDuration =>
      _completedBreakDuration + _currentBreakAccrued;

  /// Break time already consumed within the in-progress break
  /// (breakTotal - breakRemaining). Zero when not on a break.
  Duration get _currentBreakAccrued {
    final state = _currentState;
    if (state == null || !state.isBreak) return Duration.zero;
    final total = state.breakTotal;
    final remaining = state.breakRemaining;
    return total > remaining ? total - remaining : Duration.zero;
  }

  int get totalElapsedSeconds {
    if (_sessionStartTime == null) return 0;
    return DateTime.now().difference(_sessionStartTime!).inSeconds;
  }

  /// Focused seconds: wall clock since the session started minus paused time
  /// minus break time. This is the value persisted as actual_seconds and the
  /// one the score/statistics are built on.
  int get actualElapsedSeconds {
    if (_sessionStartTime == null) return 0;
    final total = DateTime.now().difference(_sessionStartTime!);
    final paused = _totalPausedDuration +
        (_pauseStartTime != null
            ? DateTime.now().difference(_pauseStartTime!)
            : Duration.zero);
    return (total - paused - totalBreakDuration).inSeconds;
  }

  void setBreakDurations(int shortBreakMinutes, int longBreakMinutes) {
    _shortBreakMinutes = shortBreakMinutes;
    _longBreakMinutes = longBreakMinutes;
  }

  void startSession(FocusSession session) {
    // Nunca dejar un timer de descanso vivo de una sesión anterior.
    _stopTimer();
    _stopBreakTimer();

    _session = session.copyWith(
      status: SessionStatus.running,
      startedAt: DateTime.now(),
    );
    _sessionStartTime = DateTime.now();
    _totalPausedDuration = Duration.zero;
    _pauseStartTime = null;
    _completedBreakDuration = Duration.zero;

    _endTimestamp = DateTime.now().add(session.plannedDuration);

    _currentState = FocusSessionState(
      session: _session,
      remaining: session.plannedDuration,
      currentCycle: 1,
    );

    _startTimer();
    _stateController.add(_currentState!);
  }

  /// Restores a persisted active session after the app was re-launched from a
  /// cold start, resuming the countdown from the wall clock so time spent
  /// while the app was dead is respected.
  void restoreSession(FocusSession session) {
    _stopTimer();
    _stopBreakTimer();

    _session = session.copyWith(status: SessionStatus.running);
    _sessionStartTime = _session.startedAt;
    _totalPausedDuration = Duration.zero;
    _pauseStartTime = null;
    _completedBreakDuration = Duration.zero;

    _currentState = FocusSessionState(
      session: _session,
      remaining: session.plannedDuration,
      currentCycle: session.completedCycles + 1,
    );

    _endTimestamp = _session.startedAt.add(session.plannedDuration);
    final remaining = recoverRemaining(_endTimestamp!);
    if (remaining == Duration.zero) {
      _handleFocusComplete();
    } else {
      _currentState = _currentState!.copyWith(remaining: remaining);
      _startTimer();
    }
    _stateController.add(_currentState!);
  }

  /// Restores a live run from a persisted snapshot, honoring the exact phase
  /// (focus cycle, break, or paused) at the time the process was killed.
  ///
  /// A snapshot that lacks the timestamp its phase needs is rejected: a
  /// partial snapshot must not complete a session on its own (REQ-LIFE-06).
  /// Returns false when the snapshot was rejected.
  bool restoreRun(FocusSession session, FocusRunSnapshot snap) {
    final hasPhaseTimestamp = snap.isOnBreak
        ? snap.breakEndAt != null
        : snap.focusEndAt != null;
    final hasPausedRemaining = snap.pausedRemaining != null;

    // Paused snapshots carry pausedRemaining; running ones need the end
    // timestamp of the phase they were in. Without either, the remaining
    // time would fall back to "now" and complete the session by accident.
    if (!snap.isPaused && !hasPhaseTimestamp) {
      return false;
    }
    if (snap.isPaused && !hasPausedRemaining) {
      return false;
    }

    _stopTimer();
    _stopBreakTimer();

    _session = session.copyWith(
      status: snap.isPaused ? SessionStatus.paused : SessionStatus.running,
    );
    _sessionStartTime = session.startedAt;
    _totalPausedDuration = snap.totalPausedDuration +
        (snap.isPaused && snap.pausedAt != null
            ? DateTime.now().difference(snap.pausedAt!)
            : Duration.zero);
    _pauseStartTime = snap.isPaused ? DateTime.now() : null;
    _completedBreakDuration = snap.totalBreakDuration;

    if (snap.isOnBreak) {
      final total = snap.breakTotal.inSeconds > 0
          ? snap.breakTotal
          : Duration(minutes: _shortBreakMinutes);
      final remaining = snap.pausedRemaining ??
          recoverRemaining(snap.breakEndAt ?? DateTime.now());
      _breakEndTimestamp = snap.breakEndAt;

      _currentState = FocusSessionState(
        session: _session,
        remaining: session.plannedDuration,
        currentCycle: snap.cycle,
        isBreak: true,
        breakRemaining: remaining,
        breakTotal: total,
        isPaused: snap.isPaused,
      );

      if (!snap.isPaused) {
        if (remaining == Duration.zero) {
          completeBreak();
        } else {
          _startBreakTimer();
        }
      }
    } else {
      final remaining = snap.pausedRemaining ??
          recoverRemaining(snap.focusEndAt ?? DateTime.now());
      _endTimestamp = snap.focusEndAt;

      _currentState = FocusSessionState(
        session: _session,
        remaining: remaining,
        currentCycle: snap.cycle,
        isPaused: snap.isPaused,
      );

      if (!snap.isPaused) {
        if (remaining == Duration.zero) {
          _handleFocusComplete();
        } else {
          _startTimer();
        }
      }
    }

    _stateController.add(_currentState!);
    return true;
  }

  /// Records a blocked-app attempt on the engine session so it is persisted
  /// through the same single source of truth as the rest of the session data.
  void recordBlockedAttempt() {
    if (_currentState == null) return;

    final current = _currentState!.session;
    _session = current.copyWith(
      blockedAttemptCount: current.blockedAttemptCount + 1,
    );
    _currentState = _currentState!.copyWith(session: _session);
    _stateController.add(_currentState!);
  }

  void pause() {
    if (_currentState == null) return;

    final newStatus = _stateMachine.transition(
      _session.status,
      SessionStatus.paused,
    );

    _session = _session.copyWith(status: newStatus);
    _stopTimer();
    _stopBreakTimer();
    _pauseStartTime = DateTime.now();

    _currentState = _currentState!.copyWith(
      session: _session,
      isPaused: true,
    );

    _stateController.add(_currentState!);
  }

  void resume() {
    if (_currentState == null) return;

    final newStatus = _stateMachine.transition(
      _session.status,
      SessionStatus.running,
    );

    _session = _session.copyWith(status: newStatus);

    if (_pauseStartTime != null) {
      _totalPausedDuration += DateTime.now().difference(_pauseStartTime!);
      _pauseStartTime = null;
    }

    if (_currentState!.isBreak) {
      _breakEndTimestamp = DateTime.now().add(_currentState!.breakRemaining);
      _startBreakTimer();
    } else {
      _endTimestamp = DateTime.now().add(_currentState!.remaining);
      _startTimer();
    }

    _currentState = _currentState!.copyWith(
      session: _session,
      isPaused: false,
    );

    _stateController.add(_currentState!);
  }

  void cancel() {
    if (_currentState == null) return;

    final newStatus = _stateMachine.transition(
      _session.status,
      SessionStatus.cancelled,
    );

    _session = _session.copyWith(
      status: newStatus,
      endedAt: DateTime.now(),
      // Focused time only: excludes pauses and breaks so the value matches
      // what the controller persists and the statistics consume.
      actualDuration: Duration(seconds: actualElapsedSeconds),
    );

    _stopTimer();
    _stopBreakTimer();

    _currentState = _currentState!.copyWith(session: _session);
    _stateController.add(_currentState!);
  }

  void complete() {
    if (_currentState == null) return;

    _session = _session.copyWith(
      status: SessionStatus.completed,
      endedAt: DateTime.now(),
      // Focused time only: the duration shown on the completion screen must
      // match the value persisted in the database.
      actualDuration: Duration(seconds: actualElapsedSeconds),
    );

    _stopTimer();
    _stopBreakTimer();

    _currentState = _currentState!.copyWith(session: _session);
    _stateController.add(_currentState!);
  }

  void startBreak(Duration breakDuration) {
    if (_currentState == null) return;

    _stopTimer();
    _foldCurrentBreak();

    _breakEndTimestamp = DateTime.now().add(breakDuration);

    _currentState = _currentState!.copyWith(
      isBreak: true,
      breakRemaining: breakDuration,
      breakTotal: breakDuration,
    );

    _startBreakTimer();
    _stateController.add(_currentState!);
  }

  /// Folds the in-progress break into the completed-break total. Safe to
  /// call multiple times: after folding, the live break accrual restarts
  /// from the current breakRemaining.
  void _foldCurrentBreak() {
    final accrued = _currentBreakAccrued;
    if (accrued > Duration.zero) {
      _completedBreakDuration += accrued;
    }
  }

  void completeBreak() {
    if (_currentState == null) return;

    _stopBreakTimer();
    _foldCurrentBreak();

    final nextCycle = _currentState!.currentCycle + 1;

    if (nextCycle > _session.cycles) {
      complete();
      return;
    }

    _currentState = _currentState!.copyWith(
      isBreak: false,
      currentCycle: nextCycle,
      breakRemaining: Duration.zero,
      breakTotal: Duration.zero,
    );

    _session = _session.copyWith(
      status: SessionStatus.running,
    );

    _endTimestamp = DateTime.now().add(_session.plannedDuration);
    _startTimer();

    _stateController.add(_currentState!);
  }

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _startBreakTimer() {
    _stopBreakTimer();
    _breakTimer =
        Timer.periodic(const Duration(seconds: 1), (_) => _breakTick());
  }

  void _stopBreakTimer() {
    _breakTimer?.cancel();
    _breakTimer = null;
  }

  void _tick() {
    if (_endTimestamp == null || _currentState == null) return;

    final now = DateTime.now();
    final remaining = _endTimestamp!.difference(now);

    if (remaining.isNegative) {
      _handleFocusComplete();
      return;
    }

    _currentState = _currentState!.copyWith(remaining: remaining);
    _stateController.add(_currentState!);
  }

  void _breakTick() {
    if (_breakEndTimestamp == null || _currentState == null) return;

    final now = DateTime.now();
    final remaining = _breakEndTimestamp!.difference(now);

    if (remaining.isNegative) {
      completeBreak();
      return;
    }

    _currentState = _currentState!.copyWith(breakRemaining: remaining);
    _stateController.add(_currentState!);
  }

  void _handleFocusComplete() {
    final completedCycles = _currentState!.currentCycle;
    final totalCycles = _session.cycles;

    final updatedSession = _session.copyWith(
      completedCycles: completedCycles,
    );

    // _session y el estado deben mantenerse sincronizados: complete(),
    // pause() y completeBreak() reconstruyen el estado desde _session.
    _session = updatedSession;
    _currentState = _currentState!.copyWith(session: updatedSession);

    if (completedCycles >= totalCycles) {
      complete();
    } else if (completedCycles % AppConstants.longBreakEveryCycles == 0) {
      startBreak(Duration(minutes: _longBreakMinutes));
    } else {
      startBreak(Duration(minutes: _shortBreakMinutes));
    }
  }

  Duration recoverRemaining(DateTime endTimestamp) {
    final now = DateTime.now();
    final remaining = endTimestamp.difference(now);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  void dispose() {
    _stopTimer();
    _stopBreakTimer();
    _stateController.close();
  }
}