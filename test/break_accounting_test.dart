import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/focus/domain/usecases/pomodoro_engine.dart';

void main() {
  final engines = <PomodoroEngine>[];

  PomodoroEngine newEngine() {
    final engine = PomodoroEngine();
    engines.add(engine);
    return engine;
  }

  tearDownAll(() {
    for (final engine in engines) {
      engine.dispose();
    }
    engines.clear();
  });

  FocusSession session({
    required DateTime startedAt,
    int cycles = 2,
  }) =>
      FocusSession(
        id: '1',
        task: 'Task',
        startedAt: startedAt,
        plannedDuration: const Duration(minutes: 25),
        cycles: cycles,
      );

  group('PomodoroEngine break accounting', () {
    test('break time elapsed while away is excluded from focused time', () {
      final engine = newEngine();
      final startedAt = DateTime.now().subtract(const Duration(minutes: 30));

      // 30 min of wall clock: 25 min focus + a 5 min break that fully
      // elapsed (ended 1 min ago) while the process was dead.
      engine.restoreRun(
        session(startedAt: startedAt),
        FocusRunSnapshot(
          isOnBreak: true,
          cycle: 1,
          breakTotal: const Duration(minutes: 5),
          breakEndAt: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      );

      expect(engine.currentState!.isBreak, isFalse);
      expect(engine.currentState!.currentCycle, 2);
      expect(engine.totalBreakDuration, const Duration(minutes: 5));
      // Focused time = 30 min wall clock - 5 min break = 25 min.
      expect(
        engine.actualElapsedSeconds,
        inInclusiveRange(25 * 60 - 10, 25 * 60 + 10),
      );
    });

    test('cancel during a break records only focused time', () {
      final engine = newEngine();
      final startedAt = DateTime.now().subtract(const Duration(minutes: 26));

      // 25 min focus done, 1 min into a 5 min break.
      engine.restoreRun(
        session(startedAt: startedAt),
        FocusRunSnapshot(
          isOnBreak: true,
          cycle: 1,
          breakTotal: const Duration(minutes: 5),
          breakEndAt: DateTime.now().add(const Duration(minutes: 4)),
        ),
      );

      engine.cancel();
      final state = engine.currentState!;
      expect(state.session.status, SessionStatus.cancelled);
      // 26 min wall clock - 1 min accrued break = 25 min focused.
      expect(
        state.session.actualDuration.inSeconds,
        inInclusiveRange(25 * 60 - 10, 25 * 60 + 10),
      );
    });

    test('startSession resets break and pause accumulators', () {
      final engine = newEngine();
      final startedAt = DateTime.now().subtract(const Duration(minutes: 26));
      engine.restoreRun(
        session(startedAt: startedAt),
        FocusRunSnapshot(
          isOnBreak: true,
          cycle: 1,
          breakTotal: const Duration(minutes: 5),
          breakEndAt: DateTime.now().add(const Duration(minutes: 4)),
        ),
      );
      expect(engine.totalBreakDuration.inMinutes, greaterThan(0));

      engine.startSession(session(startedAt: DateTime.now()));
      expect(engine.totalBreakDuration, Duration.zero);
      expect(engine.totalPausedDuration, Duration.zero);
      expect(engine.actualElapsedSeconds, inInclusiveRange(0, 2));
    });

    test('totalBreakDuration survives the snapshot JSON round trip', () {
      const snap = FocusRunSnapshot(
        isOnBreak: false,
        cycle: 2,
        totalPausedDuration: Duration(minutes: 3),
        totalBreakDuration: Duration(minutes: 10),
      );

      final restored = FocusRunSnapshot.fromJson(
        jsonDecode(jsonEncode(snap.toJson())) as Map<String, dynamic>,
      );

      expect(restored.totalBreakDuration, const Duration(minutes: 10));
      expect(restored.totalPausedDuration, const Duration(minutes: 3));
    });

    test('paused time still excluded alongside breaks', () {
      final engine = newEngine();
      final startedAt = DateTime.now().subtract(const Duration(minutes: 40));

      // 40 min wall clock: 25 focus + 5 break + 10 paused. The snapshot says
      // 10 min were already paused (pausedAt null so no extra accrual).
      engine.restoreRun(
        session(startedAt: startedAt, cycles: 1),
        FocusRunSnapshot(
          isOnBreak: false,
          cycle: 1,
          focusEndAt: DateTime.now().add(const Duration(minutes: 10)),
          totalPausedDuration: const Duration(minutes: 10),
          totalBreakDuration: const Duration(minutes: 5),
        ),
      );

      // 40 - 10 paused - 5 break = 25 min focused.
      expect(
        engine.actualElapsedSeconds,
        inInclusiveRange(25 * 60 - 10, 25 * 60 + 10),
      );
    });
  });
}
