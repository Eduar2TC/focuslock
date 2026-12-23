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
    if (controller != null && controller.session.isActive) {
      await _consumeAttempt();
      return;
    }

    try {
      final active = await ref.read(focusSessionRepositoryProvider).getActiveSession();
      if (active == null || !active.isActive || !mounted) return;

      await ref.read(focusSessionControllerProvider.notifier).restoreActiveSession(active);
      await _consumeAttempt();
    } catch (_) {
      // Non-fatal: fall back to the default task/empty state, but the failure
      // stays observable (REQ-BLK-21).
      if (!mounted) return;
      ref.read(blockingErrorProvider.notifier).state = 'blocking_error';
    }
  }

  /// Reads the pending blocked-app attempt, stores it for the card and
  /// counts it once. On a cold start this page is the one that mounts, so
  /// the attempt would otherwise be lost (REQ-BLK-24).
  Future<void> _consumeAttempt() async {
    try {
      // Peek first: only consume when a session is actually active, so an
      // attempt from a finished session is not counted (REQ-BLK-15).
      final pending =
          await ref.read(nativeFocusServiceProvider).peekLastBlockedAppAttempt();
      if (pending == null || !mounted) return;
      final sessionState = ref.read(focusSessionControllerProvider);
      if (sessionState == null || !sessionState.session.isActive) return;

      final attempt =
          await ref.read(nativeFocusServiceProvider).getLastBlockedAppAttempt();
      if (attempt == null || !mounted) return;
      final packageName = attempt['packageName'] ?? attempt.values.first;
      // Display the human name; the package is only the fallback.
      final appName = attempt['appName'] ?? packageName;
      ref.read(blockedAppAttemptProvider.notifier).state = appName;
      // Cuenta todas las intercepciones pendientes, no solo la última
      // (REQ-BLK-35).
      final count =
          await ref.read(nativeFocusServiceProvider).consumeBlockedAttempts();
      if (!mounted) return;
      await ref
          .read(focusSessionControllerProvider.notifier)
          .onBlockedAppAttempts(count);
    } catch (_) {
      // Non-fatal: the card falls back to the generic copy, but the failure
      // stays observable (REQ-BLK-21).
      if (!mounted) return;
      ref.read(blockingErrorProvider.notifier).state = 'blocking_error';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(focusSessionControllerProvider);
    final task = state?.session.task ?? l10n.blockedDefaultTask;
    // The active phase decides the countdown: during a break the focus
    // remaining is frozen, so showing it would be wrong (REQ-BLK-23).
    final remaining = state == null
        ? Duration.zero
        : (state.isBreak ? state.breakRemaining : state.remaining);
    final blockedApp = ref.watch(blockedAppAttemptProvider);
    final settings = ref.read(settingsRepositoryProvider);
    // The running session owns its mode (ADR-003).
    final isStrict = state?.session.isStrict ??
        settings.enforcementLevel == 'strict';
    final allowCancel = isStrict ? false : settings.allowCancelSession;

    // In strict mode the system back button must not dismiss the gate; in
    // normal mode back returns to the focus timer. Always handle it here so
    // the result does not depend on whether /focus was below in the stack.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isStrict) return;
        _returnToFocus();
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 16),
              const Center(child: _InterventionEmblem()),
              const SizedBox(height: 28),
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
              const SizedBox(height: 24),
              _buildIntentionCard(context, l10n, task, remaining, blockedApp),
              if (isStrict) ...[
                const SizedBox(height: 12),
                _buildStrictWarning(context, l10n),
              ],
              const SizedBox(height: 24),
              _buildActionSuite(context, l10n, ref, allowCancel),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIntentionCard(
    BuildContext context,
    AppLocalizations l10n,
    String task,
    Duration remaining,
    String? blockedApp,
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
          Text(
            l10n.blockedYouChose,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
          if (blockedApp != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.block_rounded,
                    size: 16, color: AppTheme.warningColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.blockedAppIsLocked(blockedApp),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.warningColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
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
                  Icons.track_changes_rounded,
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.timelapse_rounded,
                            size: 14, color: AppTheme.primaryColor),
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
          const Icon(Icons.verified_user_rounded,
              size: 20, color: AppTheme.tertiaryColor),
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
            // Always replace with /focus: with more than one entry in the
            // stack a pop only revealed another /blocked-app page, so the
            // user needed several taps to return to the timer (REQ-BLK-34).
            onPressed: _returnToFocus,
            icon: const Icon(Icons.arrow_back_rounded,
                size: 20, color: AppTheme.onPrimaryContainer),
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
            const Icon(Icons.psychology_rounded,
                size: 14, color: AppTheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l10n.blockedUrges,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  color: AppTheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Consume los intentos que llegaron mientras esta página ya estaba
  /// montada (p. ej. lanzamientos rápidos seguidos) antes de volver al
  /// temporizador. Si no, FocusPage encuentra el intento pendiente y reabre
  /// /blocked-app en el primer tap (REQ-BLK-34, REQ-BLK-35).
  Future<void> _returnToFocus() async {
    await _consumeAttempt();
    if (!mounted) return;
    context.go('/focus');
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
                child: const Icon(Icons.pause_circle_rounded,
                    size: 24, color: AppTheme.onErrorContainer),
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
                height: 48,
                child: TextButton(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    // Esperar el desarme antes de navegar: si falla, el error
                    // queda visible (REQ-LIFE-14).
                    try {
                      await ref
                          .read(focusSessionControllerProvider.notifier)
                          .cancel();
                    } catch (_) {
                      if (mounted) {
                        ref.read(blockingErrorProvider.notifier).state =
                            'blocking_error';
                      }
                    }
                    if (!mounted) return;
                    context.go('/home');
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    backgroundColor: AppTheme.errorColor.withValues(alpha: 0.12),
                    minimumSize: const Size(0, 48),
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

/// Candado central con una onda expansiva detrás. La onda se pinta como
/// fondo (painter) del emblema y se desborda visualmente sin ocupar espacio
/// de layout, así que nada debajo se mueve. Respeta "reducir movimiento".
class _InterventionEmblem extends StatefulWidget {
  const _InterventionEmblem();

  @override
  State<_InterventionEmblem> createState() => _InterventionEmblemState();
}

class _InterventionEmblemState extends State<_InterventionEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 112,
        height: 112,
        child: CustomPaint(
          painter: _WavePainter(animation: _controller, maxRadius: 230),
          child: const _EmblemCore(),
        ),
      ),
    );
  }
}

class _EmblemCore extends StatelessWidget {
  const _EmblemCore();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryContainer.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: const Center(
        child: Icon(Icons.lock_rounded, size: 40, color: AppTheme.primaryColor),
      ),
    );
  }
}

/// Anillo que se expande y se desvanece. Solo se repinta con la animación
/// (repaint: animation), sin reconstruir widgets.
class _WavePainter extends CustomPainter {
  _WavePainter({required this.animation, required this.maxRadius})
      : super(repaint: animation);

  final Animation<double> animation;
  final double maxRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final progress = animation.value;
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
  bool shouldRepaint(covariant _WavePainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.maxRadius != maxRadius;
}