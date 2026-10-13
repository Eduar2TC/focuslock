import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/core/utils/date_utils.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';

/// Aggregated data for the home dashboard (Today's Focus, weekly dots,
/// best streak and recent activity).
class HomeDashboardData {
  const HomeDashboardData({
    required this.todayFocusTime,
    required this.todayCompletedCount,
    required this.bestStreak,
    required this.weekActivity,
    required this.recent,
  });

  final Duration todayFocusTime;
  final int todayCompletedCount;
  final int bestStreak;
  final List<bool> weekActivity;
  final List<FocusSession> recent;

  factory HomeDashboardData.fromSessions(List<FocusSession> sessions) {
    final today = DateTime.now().startOfDay;

    var todayTime = Duration.zero;
    var todayCount = 0;
    final days = <DateTime>{};
    for (final s in sessions) {
      if (!s.isCompleted) continue;
      final day = s.startedAt.startOfDay;
      days.add(day);
      if (day == today) {
        todayTime += s.actualDuration;
        todayCount++;
      }
    }

    // Calendar-day arithmetic so the dots stay aligned across DST changes.
    final weekActivity = <bool>[
      for (var i = 6; i >= 0; i--) days.contains(today.addDays(-i)),
    ];

    final recent = [...sessions]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return HomeDashboardData(
      todayFocusTime: todayTime,
      todayCompletedCount: todayCount,
      bestStreak: computeBestStreak(days),
      weekActivity: weekActivity,
      recent: recent.take(5).toList(),
    );
  }
}
