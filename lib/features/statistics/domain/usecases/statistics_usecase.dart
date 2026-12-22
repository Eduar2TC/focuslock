import 'package:focuslock/core/constants/app_constants.dart';
import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/core/utils/date_utils.dart';
import 'package:focuslock/features/apps/data/repositories/app_repository.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';

/// Period switchers available on the statistics screen.
enum StatsPeriod { today, week, month }

/// A single bar of the focus-time chart.
class StatsBar {
  const StatsBar({
    required this.date,
    required this.value,
    this.highlighted = false,
  });

  final DateTime date;
  final Duration value;
  final bool highlighted;
}

/// Aggregated metrics for one statistics period.
class PeriodData {
  const PeriodData({
    required this.start,
    required this.end,
    required this.focusTime,
    required this.previousFocusTime,
    required this.completed,
    required this.cancelledOrInterrupted,
    required this.blockedAttempts,
    required this.bars,
    required this.dayCount,
  });

  final DateTime start;
  final DateTime end;
  final Duration focusTime;
  final Duration previousFocusTime;
  final int completed;
  final int cancelledOrInterrupted;
  final int blockedAttempts;
  final List<StatsBar> bars;
  final int dayCount;

  double get completionRate {
    final total = completed + cancelledOrInterrupted;
    return total == 0 ? 0 : completed / total;
  }

  Duration get dailyAverage => focusTime ~/ dayCount;
}

/// Everything the statistics screen needs, computed in a single pass.
class StatisticsData {
  const StatisticsData({
    required this.currentStreak,
    required this.bestStreak,
    required this.weekActivity,
    required this.weekConsistencyScore,
    required this.blockedApps,
    required this.peakHour,
    required this.beforeNoonRate,
    required this.today,
    required this.week,
    required this.month,
    required this.hasAnyCompletedEver,
  });

  final int currentStreak;
  final int bestStreak;
  final List<bool> weekActivity;
  final int weekConsistencyScore;
  final List<BlockedApp> blockedApps;
  final int peakHour;
  final double beforeNoonRate;
  final PeriodData today;
  final PeriodData week;
  final PeriodData month;

  /// True when there is any completed session in the widest window (month
  /// contains week contains today, so month is the sufficient check).
  bool get hasAnyCompleted => month.completed > 0;

  /// True when the user has ever completed a session, even outside the
  /// 30-day window. The screen uses this to decide between the onboarding
  /// empty state and the metrics view: a user with history from two months
  /// ago should still see their stats, not "no sessions".
  final bool hasAnyCompletedEver;

  PeriodData of(StatsPeriod period) {
    switch (period) {
      case StatsPeriod.today:
        return today;
      case StatsPeriod.week:
        return week;
      case StatsPeriod.month:
        return month;
    }
  }
}

/// Builds the aggregated view-model for the statistics screen.
StatisticsData computeStatistics(
  List<FocusSession> sessions,
  int currentStreak,
  List<BlockedApp> blockedApps,
) {
  final completed = sessions.where((s) => s.isCompleted).toList();
  final best = computeBestStreak(completed.map((s) => s.startedAt));

  final today = DateTime.now().startOfDay;

  final completedDays = completed
      .map((s) => s.startedAt.startOfDay)
      .toSet();

  // Calendar-day arithmetic (not Duration) so the window stays correct
  // across DST transitions.
  final weekActivity = <bool>[
    for (var i = 6; i >= 0; i--) completedDays.contains(today.addDays(-i)),
  ];

  var peakHour = -1;
  var peakCount = 0;
  var beforeNoon = 0;
  final hourCounts = <int, int>{};
  for (final s in completed) {
    final h = s.startedAt.hour;
    final count = (hourCounts[h] ?? 0) + 1;
    hourCounts[h] = count;
    if (count > peakCount) {
      peakCount = count;
      peakHour = h;
    }
    if (h < 12) beforeNoon++;
  }
  final beforeNoonRate =
      completed.isEmpty ? 0.0 : beforeNoon / completed.length;

  var consistencySum = 0.0;
  final goal = AppConstants.dailyFocusGoalMinutes.minutes;
  for (var i = 6; i >= 0; i--) {
    final day = today.addDays(-i);
    final daily = completed
        .where((s) => s.startedAt.startOfDay == day)
        .fold(Duration.zero, (sum, s) => sum + s.actualDuration);
    consistencySum += goal == Duration.zero
        ? 0
        : (daily.inSeconds / goal.inSeconds).clamp(0.0, 1.0);
  }
  final consistencyScore = (consistencySum / 7 * 100).round();

  final todayData = _buildPeriod(sessions, today, today, today, 1);
  final weekData = _buildPeriod(
    sessions,
    today.addDays(-6),
    today,
    today,
    7,
  );
  final monthData = _buildPeriod(
    sessions,
    today.addDays(-29),
    today,
    today,
    30,
    weeklyBuckets: true,
  );

  final enabledBlocked =
      blockedApps.where((app) => app.enabled).toList(growable: false);

  return StatisticsData(
    currentStreak: currentStreak,
    bestStreak: best,
    weekActivity: weekActivity,
    weekConsistencyScore: consistencyScore,
    blockedApps: enabledBlocked,
    peakHour: peakHour,
    beforeNoonRate: beforeNoonRate,
    today: todayData,
    week: weekData,
    month: monthData,
    hasAnyCompletedEver: completed.isNotEmpty,
  );
}

Duration _sumFocus(
    List<FocusSession> list, bool Function(FocusSession) filter) {
  return list
      .where(filter)
      .fold(Duration.zero, (sum, s) => sum + s.actualDuration);
}

PeriodData _buildPeriod(
  List<FocusSession> all,
  DateTime from,
  DateTime to,
  DateTime today,
  int dayCount, {
  bool weeklyBuckets = false,
}) {
  final periodStart = from.startOfDay;
  final periodEnd = to.startOfDay;
  // Aritmética de calendario: el periodo anterior tiene exactamente
  // [dayCount] días y termina el día previo al inicio. No se usa
  // difference().inDays porque un cambio de horario lo deja en N-1.
  final prevStart = periodStart.addDays(-dayCount);
  final prevEnd = periodStart.addDays(-1);

  bool inRange(DateTime day, DateTime start, DateTime end) =>
      !day.isBefore(start) && !day.isAfter(end);

  final inPeriod = all.where((s) {
    return inRange(s.startedAt.startOfDay, periodStart, periodEnd);
  }).toList();

  final prevPeriod = all.where((s) {
    return inRange(s.startedAt.startOfDay, prevStart, prevEnd);
  }).toList();

  // Las barras solo cuentan sesiones completadas, igual que focusTime,
  // para que el total y las barras cuadren.
  final bars = <StatsBar>[];
  if (weeklyBuckets) {
    for (var i = 0; i < 5; i++) {
      final start = periodEnd.addDays(-(29 - 6 * i));
      final end = start.addDays(5);
      final value = _sumFocus(
        all,
        (s) => s.isCompleted && inRange(s.startedAt.startOfDay, start, end),
      );
      bars.add(StatsBar(
        date: start,
        value: value,
        highlighted: i == 4,
      ));
    }
  } else {
    for (var i = dayCount - 1; i >= 0; i--) {
      final date = periodEnd.addDays(-i);
      final value = _sumFocus(
        all,
        (s) => s.isCompleted && s.startedAt.startOfDay == date,
      );
      bars.add(StatsBar(
        date: date,
        value: value,
        highlighted: date == today,
      ));
    }
  }

  return PeriodData(
    start: periodStart,
    end: periodEnd,
    focusTime: _sumFocus(inPeriod, (s) => s.isCompleted),
    previousFocusTime: _sumFocus(prevPeriod, (s) => s.isCompleted),
    completed: inPeriod.where((s) => s.isCompleted).length,
    cancelledOrInterrupted: inPeriod
        .where((s) => s.isCancelled || s.status == SessionStatus.interrupted)
        .length,
    blockedAttempts: inPeriod.fold(0, (sum, s) => sum + s.blockedAttemptCount),
    bars: bars,
    dayCount: dayCount,
  );
}