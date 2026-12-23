import 'package:flutter_test/flutter_test.dart';
import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/core/utils/date_utils.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';
import 'package:focuslock/features/statistics/domain/usecases/statistics_usecase.dart';

void main() {
  final today = DateTime.now().startOfDay;

  FocusSession completedOn(DateTime day, {int minutes = 25}) => FocusSession(
        id: 'id-$day-${day.millisecondsSinceEpoch}',
        task: 'Task',
        startedAt: day.add(const Duration(hours: 9)),
        plannedDuration: Duration(minutes: minutes),
        actualDuration: Duration(minutes: minutes),
        status: SessionStatus.completed,
      );

  group('computeBestStreak (via computeStatistics)', () {
    test('consecutive days produce a streak of that length', () {
      final sessions = [
        completedOn(today),
        completedOn(today.addDays(-1)),
        completedOn(today.addDays(-2)),
      ];
      final data = computeStatistics(sessions, 3, []);
      expect(data.bestStreak, 3);
    });

    test('a gap resets the streak run', () {
      final sessions = [
        completedOn(today),
        completedOn(today.addDays(-1)),
        // gap: today - 2 missing
        completedOn(today.addDays(-3)),
      ];
      final data = computeStatistics(sessions, 2, []);
      expect(data.bestStreak, 2);
    });

    test('best streak survives a DST transition week', () {
      // November in most DST zones: crossing the transition used to make
      // `difference(prev).inDays` report 0 and reset the run.
      final sessions = [
        for (var i = 0; i < 6; i++) completedOn(today.addDays(-i)),
      ];
      final data = computeStatistics(sessions, 6, []);
      expect(data.bestStreak, 6);
    });
  });

  group('weekActivity', () {
    test('marks exactly the last 7 calendar days with activity', () {
      final sessions = [
        completedOn(today),
        completedOn(today.addDays(-6)),
        completedOn(today.addDays(-8)), // outside the window
      ];
      final data = computeStatistics(sessions, 1, []);
      expect(data.weekActivity, hasLength(7));
      expect(data.weekActivity.first, isTrue); // -6 days
      expect(data.weekActivity.last, isTrue); // today
      expect(data.weekActivity[3], isFalse); // -3 days
    });
  });

  group('period aggregation', () {
    test('today period counts only completed sessions of today', () {
      final sessions = [
        completedOn(today, minutes: 30),
        FocusSession(
          id: 'cancelled',
          task: 'Task',
          startedAt: today.add(const Duration(hours: 10)),
          plannedDuration: const Duration(minutes: 25),
          status: SessionStatus.cancelled,
        ),
        completedOn(today.addDays(-1)), // belongs to week, not today
      ];
      final data = computeStatistics(sessions, 0, []);

      expect(data.today.completed, 1);
      expect(data.today.focusTime, const Duration(minutes: 30));
      expect(data.today.cancelledOrInterrupted, 1);
      expect(data.today.completionRate, 0.5);
      expect(data.today.bars, hasLength(1));
    });

    test('week focus time excludes sessions outside the 7-day window', () {
      final sessions = [
        completedOn(today, minutes: 25),
        completedOn(today.addDays(-6), minutes: 25),
        completedOn(today.addDays(-7), minutes: 25), // previous period
      ];
      final data = computeStatistics(sessions, 0, []);

      expect(data.week.completed, 2);
      expect(data.week.focusTime, const Duration(minutes: 50));
      expect(data.week.previousFocusTime, const Duration(minutes: 25));
      expect(data.week.bars, hasLength(7));
    });

    test('month period uses five weekly buckets', () {
      final sessions = [completedOn(today)];
      final data = computeStatistics(sessions, 0, []);
      expect(data.month.bars, hasLength(5));
      expect(data.month.bars.last.highlighted, isTrue);
      expect(data.month.bars.first.highlighted, isFalse);
    });

    test('sums blocked attempts across the period', () {
      final base = completedOn(today);
      final sessions = [
        base.copyWith(blockedAttemptCount: 3),
        completedOn(today.addDays(-2)).copyWith(blockedAttemptCount: 2),
      ];
      final data = computeStatistics(sessions, 0, []);
      expect(data.week.blockedAttempts, 5);
    });
  });

  group('hasAnyCompleted', () {
    test('is false with no completed sessions', () {
      final data = computeStatistics(const [], 0, []);
      expect(data.hasAnyCompleted, isFalse);
      expect(data.hasAnyCompletedEver, isFalse);
    });

    test('is true when any session completed in the month window', () {
      final data = computeStatistics([completedOn(today)], 1, []);
      expect(data.hasAnyCompleted, isTrue);
      expect(data.hasAnyCompletedEver, isTrue);
    });

    test('hasAnyCompletedEver stays true for history outside the 30-day window', () {
      // Completed 60 days ago: outside the month window, but the user has
      // history and should see stats, not the onboarding empty state.
      final data = computeStatistics([completedOn(today.addDays(-60))], 0, []);
      expect(data.hasAnyCompleted, isFalse);
      expect(data.hasAnyCompletedEver, isTrue);
    });
  });

  group('calendar date helpers', () {
    test('addDays crosses month boundaries correctly', () {
      expect(
        DateTime(2026, 1, 31).addDays(1),
        DateTime(2026, 2, 1),
      );
      expect(
        DateTime(2026, 3, 1).addDays(-1),
        DateTime(2026, 2, 28),
      );
    });

    test('startOfDay normalizes time-of-day', () {
      final moment = DateTime(2026, 6, 15, 13, 45, 30);
      expect(moment.startOfDay, DateTime(2026, 6, 15));
    });
  });
}
