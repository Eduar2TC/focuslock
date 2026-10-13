import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/theme/app_theme.dart';

class BlockedAppPage extends ConsumerStatefulWidget {
  const BlockedAppPage({super.key});

  @override
  ConsumerState<BlockedAppPage> createState() => _BlockedAppPageState();
}

class _BlockedAppPageState extends ConsumerState<BlockedAppPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreSession());
  }

  /// On a cold start the controller is empty, so restore the persisted
  /// active session (re-hydrating the countdown) to render the real task and
  /// remaining time, and surface any app that triggered the blocking.
  Future<void> _restoreSession() async {
    final controller = ref.read(focusSessionControllerProvider);
    if (controller != null && controller.session.isActive) return;

    try {
      final active = await ref.read(focusSessionRepositoryProvider).getActiveSession();
      if (active == null || !active.isActive || !mounted) return;

      await ref.read(focusSessionControllerProvider.notifier).restoreActiveSession(active);

      final attempt = await ref.read(nativeFocusServiceProvider).getLastBlockedAppAttempt();
      if (attempt != null && mounted) {
        final packageName = attempt['packageName'] ?? attempt.values.first;
        ref.read(blockedAppAttemptProvider.notifier).state = packageName;
      }
    } catch (_) {
      // Non-fatal: fall back to the default task/empty state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(focusSessionControllerProvider);
    final attemptedPackage = ref.watch(blockedAppAttemptProvider);
    final session = state?.session;
    final task = session?.task ?? l10n.blockedDefaultTask;
    final remaining = state?.remaining ?? Duration.zero;
    final progress = state?.progress ?? 0.0;
    final planned = state?.session.plannedDuration ?? Duration.zero;
    final settings = ref.read(settingsRepositoryProvider);
    final isStrict = settings.enforcementLevel == 'strict';
    final allowCancel = isStrict ? false : settings.allowCancelSession;

    final appName = _blockedAppName(ref, l10n, attemptedPackage);
    // In strict mode the system back button must not dismiss the gate; in
    // normal mode back returns to the focus timer.
    return PopScope(
      canPop: !isStrict,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Column(
                children: [
                  // Fixed-size box: the wave animates its own radius internally
                  // (via CustomPaint) and overflows visually with Clip.none,
                  // but the space this reserves in the Column never changes,
                  // so nothing below it ever shifts.
                  const SizedBox(
                    width: 130,
                    height: 130,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        RepaintBoundary(child: _WaveAnimation(maxRadius: 230)),
                        RepaintBoundary(child: _Emblem()),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildBadge(l10n),
                  const SizedBox(height: 18),
                  Text(
                    l10n.blockedStayFocused,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.blockedBreathe,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildIntentionCard(context, l10n, task, remaining, progress, planned),
              const SizedBox(height: 12),
              _buildBlockedAppCard(context, l10n, appName),
              const SizedBox(height: 12),
              if (isStrict) _buildStrictWarning(context, l10n),
              const SizedBox(height: 24),
              _buildActionSuite(context, l10n, ref, allowCancel),
            ],
          ),
        ),
      ),
    );
  }

  String _blockedAppName(WidgetRef ref, AppLocalizations l10n, String? packageName) {
    if (packageName == null) return l10n.blockedFallbackApp;
    final repository = ref.read(appRepositoryProvider);
    final match = repository.getBlockedApps().where((a) => a.packageName == packageName).toList();
    if (match.isNotEmpty && match.first.appName.isNotEmpty) {
      return match.first.appName;
    }
    return packageName;
  }

  Widget _buildBadge(AppLocalizations l10n) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 6,
              height: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l10n.blockedInterventionGate,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntentionCard(
    BuildContext context,
    AppLocalizations l10n,
    String task,
    Duration remaining,
    double progress,
    Duration planned,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.blockedYouChose,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: AppTheme.onSurfaceVariant,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primaryContainer.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  l10n.blockedDeepWork,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.terminal_rounded,
                  size: 24,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.timelapse_rounded, size: 14, color: AppTheme.primaryColor),
                        const SizedBox(width: 6),
                        Text(
                          l10n.blockedTimeRemaining(remaining.timerFormatted),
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
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(9999),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: AppTheme.surfaceContainerHighest,
              valueColor: const AlwaysStoppedAnimation(AppTheme.primaryColor),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text(
                '00:00',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              Text(
                l10n.blockedSessionTarget(planned.inMinutes),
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

  Widget _buildBlockedAppCard(
    BuildContext context,
    AppLocalizations l10n,
    String appName,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.block_rounded, size: 20, color: AppTheme.tertiaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.blockedAppIsLocked(appName),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.blockedFocusShield,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.lock_rounded, size: 20, color: AppTheme.onSurfaceVariant),
        ],
      ),
    );
  }

  Widget _buildStrictWarning(BuildContext context, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified_user_rounded, size: 20, color: AppTheme.tertiaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.blockedStrictActive,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.blockedStrictWarning,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionSuite(
    BuildContext context,
    AppLocalizations l10n,
    WidgetRef ref,
    bool allowCancel,
  ) {
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/focus');
              }
            },
            icon: const Icon(Icons.arrow_back_rounded, size: 20, color: AppTheme.onPrimaryContainer),
            label: Text(l10n.blockedReturnToFocus),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primaryContainer,
              foregroundColor: AppTheme.onPrimaryContainer,
              shape: const StadiumBorder(),
            ),
          ),
        ),
        if (allowCancel) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: TextButton.icon(
              onPressed: () => _showAbandonSheet(context, l10n, ref),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.onSurfaceVariant,
                backgroundColor: AppTheme.cardColor,
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.lock_open_rounded, size: 18),
              label: Text(l10n.blockedEndSessionAnyway),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.psychology_rounded, size: 14, color: AppTheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              l10n.blockedUrges,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _showAbandonSheet(
    BuildContext context,
    AppLocalizations l10n,
    WidgetRef ref,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceContainerHigh,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppTheme.errorContainer,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pause_circle_rounded, size: 24, color: AppTheme.onErrorContainer),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.blockedBreakStreak,
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                l10n.blockedBreath,
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext).textTheme.bodySmall?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: AppTheme.onPrimaryColor,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(l10n.blockedKeepGoing),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    ref.read(focusSessionControllerProvider.notifier).cancel();
                    context.go('/home');
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(l10n.blockedQuitSession),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Center emblem: only the outer glow pulses (opacity), so only that piece
/// is wrapped in AnimatedBuilder. The base circles, icon and orbit dots are
/// built once and never rebuilt on animation ticks.
class _Emblem extends StatefulWidget {
  const _Emblem();

  @override
  State<_Emblem> createState() => _EmblemState();
}

class _EmblemState extends State<_Emblem> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static final List<Offset> _dotOffsets = [
    for (final angle in [0.0, 1.2, 2.4, 3.6]) Offset(57 + 52 * math.cos(angle) - 1.5, 57 + 52 * math.sin(angle) - 1.5),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 130,
      height: 130,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              return Opacity(
                opacity: 0.35 + (0.3 * (1 - t)),
                child: child,
              );
            },
            child: Container(
              width: 136,
              height: 136,
              decoration: BoxDecoration(
                color: AppTheme.primaryContainer.withValues(alpha: 0.25),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryContainer.withValues(alpha: 0.25),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
            ),
          ),
          const _EmblemStatic(),
          for (final offset in _dotOffsets)
            Positioned(
              left: offset.dx,
              top: offset.dy,
              child: const _OrbitDot(),
            ),
        ],
      ),
    );
  }
}

class _EmblemStatic extends StatelessWidget {
  const _EmblemStatic();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 112,
          height: 112,
          decoration: const BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
        ),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppTheme.cardColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: const Icon(
            Icons.lock_rounded,
            size: 34,
            color: AppTheme.primaryColor,
          ),
        ),
      ],
    );
  }
}

class _OrbitDot extends StatelessWidget {
  const _OrbitDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 3,
      height: 3,
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.7),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Expanding wave ring. Painted directly with CustomPainter instead of an
/// animated Container/BoxDecoration, so each tick only re-runs paint() —
/// no widget/element/render-object rebuilding, no new Decoration/Gradient
/// objects allocated through the widget tree. `maxRadius` controls how far
/// the ring expands before fading out and looping.
class _WaveAnimation extends StatefulWidget {
  const _WaveAnimation({this.maxRadius = 100});

  final double maxRadius;

  @override
  State<_WaveAnimation> createState() => _WaveAnimationState();
}

class _WaveAnimationState extends State<_WaveAnimation> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.maxRadius * 2,
      height: widget.maxRadius * 2,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            size: Size.square(widget.maxRadius * 2),
            painter: _WavePainter(
              progress: _controller.value,
              maxRadius: widget.maxRadius,
            ),
          );
        },
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter({required this.progress, required this.maxRadius});

  final double progress;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = progress * maxRadius;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppTheme.primaryColor.withAlpha(0),
          AppTheme.primaryColor.withValues(alpha: 0.35 * (1 - progress)),
          AppTheme.primaryColor.withValues(alpha: 0.15 * (1 - progress)),
        ],
        stops: const [0.0, 0.85, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter oldDelegate) => oldDelegate.progress != progress;
}
