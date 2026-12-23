import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/core/constants/app_constants.dart';
import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/core/utils/date_utils.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/motion/motion.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  static const HomeDashboardData _emptyDashboard = HomeDashboardData(
    todayFocusTime: Duration.zero,
    todayCompletedCount: 0,
    bestStreak: 0,
    weekActivity: [false, false, false, false, false, false, false],
    recent: [],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final hasActiveSession = ref.watch(
      focusSessionControllerProvider.select((s) => s?.session.isActive ?? false),
    );
    final dashboardAsync = ref.watch(homeDashboardProvider);
    final currentStreakAsync = ref.watch(currentStreakProvider);
    final dashboard = dashboardAsync.maybeWhen(
      data: (data) => data,
      orElse: () => _emptyDashboard,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      children: [
        _buildHeader(context, l10n, hasActiveSession),
        const SizedBox(height: 20),
        _buildFocusSummaryCard(context, l10n, dashboard),
        const SizedBox(height: 16),
        _buildStartOrResumeButton(context, l10n, hasActiveSession),
        const SizedBox(height: 20),
        _buildStreakCard(context, l10n, dashboardAsync, currentStreakAsync),
        const SizedBox(height: 28),
        _buildRecentActivity(context, l10n, dashboard.recent),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    AppLocalizations l10n,
    bool hasActiveSession,
  ) {
    final now = DateTime.now();
    final dateLabel = DateFormat('EEEE, MMM d', l10n.localeName).format(now);
    final greeting = now.greeting(l10n);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          dateLabel,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
            color: AppTheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          greeting,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          hasActiveSession
              ? l10n.homeScheduleActive
              : l10n.homeScheduleReady,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildFocusSummaryCard(
    BuildContext context,
    AppLocalizations l10n,
    HomeDashboardData data,
  ) {
    final goal = AppConstants.dailyFocusGoalMinutes.minutes;
    final goalLabel = goal.formattedShort;
    final percent = goal.inSeconds == 0
        ? 0.0
        : (data.todayFocusTime.inSeconds / goal.inSeconds).clamp(0.0, 1.0);
    final percentLabel = (percent * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.homeTitle,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                data.todayFocusTime.formattedShort,
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(width: 8),
              Text(
                '/ $goalLabel',
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 6,
              backgroundColor: AppTheme.surfaceContainerHigh,
              valueColor: const AlwaysStoppedAnimation(AppTheme.primaryContainer),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.homeSessionsCompleted(data.todayCompletedCount),
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.onSurface,
                  ),
                ),
              ),
              Text(
                l10n.homeGoalPercent(percentLabel),
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStartOrResumeButton(
    BuildContext context,
    AppLocalizations l10n,
    bool hasActiveSession,
  ) {
    final label = hasActiveSession ? l10n.homeResumeSession : l10n.homeStartButton;
    final icon = hasActiveSession ? Icons.timer_rounded : Icons.play_arrow_rounded;

    void onPressed() =>
        hasActiveSession ? context.go('/focus') : context.push('/pre-session');

    return SizedBox(
      width: double.infinity,
      height: 60,
      child: PressableScale(
        onTap: onPressed,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 24),
          label: Text(label),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.primaryContainer,
            foregroundColor: AppTheme.onPrimaryContainer,
            elevation: 8,
            shadowColor: AppTheme.primaryContainer.withValues(alpha: 0.4),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ).copyWith(
            elevation: const WidgetStatePropertyAll(8),
          ),
        ),
      ),
    );
  }

  Widget _buildStreakCard(
    BuildContext context,
    AppLocalizations l10n,
    AsyncValue<HomeDashboardData> dashboardAsync,
    AsyncValue<int> currentStreakAsync,
  ) {
    final data = dashboardAsync.maybeWhen(data: (d) => d, orElse: () => null);
    final streak = currentStreakAsync.maybeWhen(data: (v) => v, orElse: () => 0);
    final bestStreak = data?.bestStreak ?? 0;
    final week = data?.weekActivity ?? const <bool>[];

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppTheme.tertiaryColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  size: 20,
                  color: AppTheme.tertiaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.homeStreakLabel(streak),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      l10n.homeBestStreak(bestStreak),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (week.length == 7)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (i) {
                return _WeekDayDot(
                  label: DateFormat('E', l10n.localeName)
                      .format(DateTime.now().addDays(-(6 - i)))
                      .substring(0, 1),
                  active: week[i],
                  isToday: i == 6,
                );
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentActivity(
    BuildContext context,
    AppLocalizations l10n,
    List<FocusSession> recent,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              l10n.homeRecentActivity,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 18),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => context.go('/statistics'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.homeViewAll),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (recent.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.cardColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.history, size: 20, color: AppTheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.homeRecentEmpty,
                    style: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      color: AppTheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          ...recent.map((session) => _RecentActivityItem(session: session)),
      ],
    );
  }
}

class _WeekDayDot extends StatelessWidget {
  const _WeekDayDot({
    required this.label,
    required this.active,
    required this.isToday,
  });

  final String label;
  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final fillColor = isToday ? AppTheme.primaryColor : AppTheme.primaryContainer;
    final fgColor = isToday ? AppTheme.onPrimaryColor : AppTheme.onPrimaryContainer;

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 11,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
            color: isToday ? AppTheme.primaryColor : AppTheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: active ? fillColor : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: active ? fillColor : AppTheme.surfaceContainerHighest,
              width: 1,
            ),
            boxShadow: isToday && active
                ? [
                    BoxShadow(
                      color: AppTheme.primaryColor.withValues(alpha: 0.35),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: active ? Icon(Icons.check_rounded, size: 14, color: fgColor) : null,
        ),
      ],
    );
  }
}

class _RecentActivityItem extends StatelessWidget {
  const _RecentActivityItem({required this.session});

  final FocusSession session;

  @override
  Widget build(BuildContext context) {
    final completed = session.isCompleted;
    final l10n = AppLocalizations.of(context)!;
    final statusLabel = completed ? l10n.homeRecentCompleted : l10n.homeRecentCancelled;
    final statusColor = completed ? AppTheme.primaryContainer : AppTheme.errorColor;

    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              completed ? Icons.check_circle_rounded : Icons.cancel_rounded,
              size: 20,
              color: completed ? AppTheme.primaryColor : AppTheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.task,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${session.actualDuration.formattedShort} • ${session.startedAt.timeFormatted(l10n)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                statusLabel,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}