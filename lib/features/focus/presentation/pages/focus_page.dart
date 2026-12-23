import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:focuslock/l10n/app_localizations.dart';
import 'package:focuslock/shared/motion/motion.dart';
import 'package:focuslock/shared/theme/app_theme.dart';
import 'package:focuslock/core/extensions/extensions.dart';
import 'package:focuslock/app/dependencies.dart';
import 'package:focuslock/core/models/app_models.dart';
import 'package:focuslock/features/focus/domain/entities/focus_session_state.dart';

/// Datos que cambian rara vez durante una sesión. La página solo se
/// reconstruye cuando este record cambia (los records comparan por valor);
/// el segundero lo pinta únicamente [_TimerRing].
typedef _FocusView = ({
  bool active,
  bool isBreak,
  bool isPaused,
  bool isStrict,
  int cycle,
  int cycles,
  String task,
});

_FocusView? _toView(FocusSessionState? s) {
  if (s == null) return null;
  return (
    active: s.session.isActive,
    isBreak: s.isBreak,
    isPaused: s.isPaused,
    isStrict: s.session.isStrict,
    cycle: s.currentCycle,
    cycles: s.session.cycles,
    task: s.session.task,
  );
}

class FocusPage extends ConsumerStatefulWidget {
  const FocusPage({super.key});

  @override
  ConsumerState<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends ConsumerState<FocusPage>
    with WidgetsBindingObserver {
  bool _sessionStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _recoverOrStartSession();
      _checkBlockedAppAttempt();
      _refreshNotificationPermission();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkBlockedAppAttempt();
      _refreshNotificationPermission();
      // Permissions may have been revoked while we were in the background.
      ref.read(focusSessionControllerProvider.notifier).refreshBlockingStatus();
    }
  }

  /// The session blocks without the notification permission; the UI only
  /// warns that the status notification will not be shown (REQ-BLK-29).
  Future<void> _refreshNotificationPermission() async {
    try {
      final result =
          await ref.read(nativeFocusServiceProvider).hasRequiredPermissions();
      if (!mounted) return;
      ref.read(notificationsEnabledProvider.notifier).state =
          result['notifications'] ?? true;
    } catch (_) {
      // Non-Android environment: leave the default (enabled), but do not
      // swallow the failure silently (REQ-BLK-21).
      if (!mounted) return;
      ref.read(blockingErrorProvider.notifier).state = 'blocking_error';
    }
  }

  Future<void> _checkBlockedAppAttempt() async {
    if (!mounted) return;
    try {
      // Peek first: consuming the attempt before knowing there is an active
      // session would drop it when the session already ended (REQ-BLK-15).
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
      if (mounted) {
        // Replace the stack instead of pushing: app.dart also navigates to
        // /blocked-app on an interception, and stacking two copies made
        // "Volver al enfoque" need several taps (REQ-BLK-34).
        final last = GoRouter.of(context)
            .routerDelegate
            .currentConfiguration
            .lastOrNull;
        if (last?.matchedLocation != '/blocked-app') {
          context.go('/blocked-app');
        }
      }
    } catch (_) {
      // El fallo del puente no puede quedar mudo (REQ-BLK-21).
      if (!mounted) return;
      ref.read(blockingErrorProvider.notifier).state = 'blocking_error';
    }
  }

  Future<void> _recoverOrStartSession() async {
    if (_sessionStarted) return;
    _sessionStarted = true;
    final controller = ref.read(focusSessionControllerProvider.notifier);
    final sessionState = ref.read(focusSessionControllerProvider);

    if (sessionState != null) {
      if (sessionState.session.isActive) {
        controller.recoverSession();
      } else if (sessionState.session.isCompleted ||
          sessionState.session.isCancelled) {
        // Never restart a session that already ended.
      } else {
        await controller.startSession();
        // Strict mode aborts the session when blocking could not be armed.
        // Send the user to the permissions gate instead of a dead timer.
        final after = ref.read(focusSessionControllerProvider);
        if (mounted &&
            after?.session.isCancelled == true &&
            controller.blockingError != null) {
          context.go('/permissions');
        }
      }
      return;
    }

    try {
      final active =
          await ref.read(focusSessionRepositoryProvider).getActiveSession();
      if (active != null && active.isActive && mounted) {
        await controller.restoreActiveSession(active);
      }
    } catch (_) {
      // Restore failure is observable: the user can start a fresh session
      // (REQ-BLK-21).
      if (!mounted) return;
      ref.read(blockingErrorProvider.notifier).state = 'blocking_error';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final view = ref.watch(focusSessionControllerProvider.select(_toView));

    if (view == null) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // The running session owns its mode; the global setting only decides the
    // next session (ADR-003).
    final isStrict = view.isStrict;
    final blockingStatus = ref.watch(blockingStatusProvider);
    final blockingError = ref.watch(blockingErrorProvider);
    final blockedCount = blockingStatus.packages.length;

    // Mientras la sesión está activa, "atrás" no abandona la pantalla
    // directamente: en estricto se ignora; en estándar pide confirmación.
    return PopScope(
      canPop: !view.active,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isStrict) return;
        _confirmLeave(l10n);
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const SizedBox(height: 16),
                _buildModeChip(l10n, isStrict, view.cycle, view.cycles),
                // El anillo se adapta al espacio disponible (alto y ancho),
                // así no desborda en pantallas bajas.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final size = math.min(
                        320.0,
                        math.min(box.maxWidth, box.maxHeight),
                      );
                      return Center(
                        child: _TimerRing(size: size, isStrict: isStrict),
                      );
                    },
                  ),
                ),
                _buildTaskContext(
                  l10n,
                  view.task,
                  blockedCount,
                  blockingStatus,
                  blockingError,
                ),
                const SizedBox(height: 28),
                PhaseSwitcher(
                  phase: view.isBreak ? 'break' : 'focus',
                  child: view.isBreak
                      ? _buildBreakActions(l10n)
                      : _buildControls(l10n, view.isPaused, isStrict),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeChip(
    AppLocalizations l10n,
    bool isStrict,
    int currentCycle,
    int totalCycles,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppTheme.primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            isStrict ? l10n.focusModeStrict : l10n.focusModeStandard,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            '•',
            style: TextStyle(color: AppTheme.outlineColor, fontSize: 12),
          ),
          const SizedBox(width: 8),
          Text(
            l10n.focusCycleIndicator(currentCycle, totalCycles).toUpperCase(),
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskContext(
    AppLocalizations l10n,
    String task,
    int blockedCount,
    BlockingStatus status,
    String? blockingError,
  ) {
    final effective = status.effective;
    final withExit = effective && status.allowEmergencyExit;
    // 0 apps bloqueadas no es "protegido" (REQ-BLK-37).
    final protected = effective && blockedCount > 0;
    final String label;
    if (withExit) {
      label = l10n.focusBlockingWithExit;
    } else if (protected) {
      label = l10n.focusLockedDownCount(blockedCount);
    } else if (effective) {
      // Armado y bound pero sin apps: no hay nada que bloquear.
      label = l10n.focusBlockingNoApps;
    } else if (status.unknownState) {
      // El puente no respondió: no es "falta permiso" (REQ-BLK-36).
      label = l10n.focusBlockingInactiveReason(
        l10n.focusBlockingReasonUnknown,
      );
    } else if (!status.permissionEnabled) {
      label = l10n.focusBlockingInactiveReason(
        l10n.focusBlockingReasonPermission,
      );
    } else if (!status.serviceBound) {
      label = l10n.focusBlockingInactiveReason(
        l10n.focusBlockingReasonService,
      );
    } else if (blockingError != null) {
      label = l10n.focusBlockingInactiveReason(
        l10n.focusBlockingReasonError,
      );
    } else {
      label = l10n.focusBlockingInactive;
    }

    return Column(
      children: [
        Text(
          task,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              protected
                  ? Icons.verified_user_rounded
                  : Icons.gpp_maybe_rounded,
              size: 15,
              color: protected
                  ? AppTheme.secondaryColor
                  : AppTheme.warningColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  color: protected
                      ? AppTheme.onSurfaceVariant
                      : AppTheme.warningColor,
                ),
              ),
            ),
          ],
        ),
        if (!ref.watch(notificationsEnabledProvider)) ...[
          const SizedBox(height: 6),
          Text(
            l10n.notificationsDisabledHint,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 11,
              color: AppTheme.warningColor,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildControls(AppLocalizations l10n, bool isPaused, bool isStrict) {
    final controller = ref.read(focusSessionControllerProvider.notifier);
    final settings = ref.read(settingsRepositoryProvider);
    // Strict sessions never allow cancelling, regardless of the stored
    // settings value (which the Settings screen may have changed).
    final allowCancel = isStrict ? false : settings.allowCancelSession;

    return Column(
      children: [
        if (!isStrict)
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: () => _safeCall(
                () => isPaused ? controller.resume() : controller.pause(),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: isPaused
                    ? AppTheme.primaryContainer
                    : AppTheme.surfaceContainerHigh,
                foregroundColor:
                    isPaused ? AppTheme.onPrimaryContainer : AppTheme.onSurface,
                shape: const StadiumBorder(),
              ),
              icon: Icon(
                isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 20,
                color: isPaused
                    ? AppTheme.onPrimaryContainer
                    : AppTheme.primaryColor,
              ),
              label: Text(isPaused ? l10n.focusResume : l10n.focusPause),
            ),
          )
        else
          Text(
            l10n.focusPauseDisabledStrict,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              color: AppTheme.onSurfaceVariant,
            ),
          ),
        if (allowCancel) ...[
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => _showEndSessionSheet(l10n),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.outlineColor,
              minimumSize: const Size(0, 40),
            ),
            icon: const Icon(Icons.power_settings_new_rounded, size: 15),
            label: Text(l10n.focusEndSessionEarly),
          ),
        ],
      ],
    );
  }

  Widget _buildBreakActions(AppLocalizations l10n) {
    final controller = ref.read(focusSessionControllerProvider.notifier);
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton.icon(
        onPressed: () => _safeCall(() => controller.completeBreak()),
        icon: const Icon(Icons.skip_next_rounded,
            size: 20, color: AppTheme.onPrimaryContainer),
        label: Text(l10n.focusSkipBreak),
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primaryContainer,
          foregroundColor: AppTheme.onPrimaryContainer,
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  void _safeCall(VoidCallback action) {
    try {
      action();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.sessionActionError),
        ),
      );
    }
  }

  /// Botón "atrás" en modo estándar: la sesión sigue corriendo en segundo
  /// plano y se puede reanudar desde Inicio.
  Future<void> _confirmLeave(AppLocalizations l10n) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.focusExitDialogTitle),
        content: Text(l10n.focusExitDialogContent),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.focusExitDialogStay),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.focusExitDialogExit),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      context.go('/home');
    }
  }

  void _showEndSessionSheet(AppLocalizations l10n) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceContainerHigh,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.errorContainer.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_rounded,
                    size: 20, color: AppTheme.errorColor),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.focusSheetTitle,
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                l10n.focusSheetBody,
                textAlign: TextAlign.center,
                style: Theme.of(sheetContext)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 13),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppTheme.surfaceContainerHighest,
                          side: BorderSide.none,
                        ),
                        child: Text(l10n.focusExitDialogStay),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          // Esperar el desarme antes de navegar: si falla, el
                          // error queda visible (REQ-LIFE-14).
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
                          // `context` es el del State (no el del sheet, que
                          // ya se cerró).
                          context.go('/home');
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.errorContainer,
                          foregroundColor: AppTheme.onErrorContainer,
                        ),
                        child: Text(l10n.focusSheetConfirm),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Único widget que se reconstruye cada segundo.
class _TimerRing extends ConsumerWidget {
  const _TimerRing({required this.size, required this.isStrict});

  final double size;
  final bool isStrict;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final s = ref.watch(focusSessionControllerProvider);
    if (s == null) return const SizedBox.shrink();

    final isBreak = s.isBreak;
    final remaining = isBreak ? s.breakRemaining : s.remaining;
    final total = isBreak ? s.breakTotal : s.session.plannedDuration;
    final fraction =
        total.inSeconds <= 0 ? 0.0 : remaining.inSeconds / total.inSeconds;

    return _FocusRing(
      size: size,
      fraction: fraction,
      child: _TimerCenter(
        l10n: l10n,
        remaining: remaining,
        isBreak: isBreak,
        isPaused: s.isPaused,
        isStrict: isStrict,
      ),
    );
  }
}

class _TimerCenter extends StatelessWidget {
  const _TimerCenter({
    required this.l10n,
    required this.remaining,
    required this.isBreak,
    required this.isPaused,
    required this.isStrict,
  });

  final AppLocalizations l10n;
  final Duration remaining;
  final bool isBreak;
  final bool isPaused;
  final bool isStrict;

  @override
  Widget build(BuildContext context) {
    // "Modo restringido" solo en estricto; en estándar no se muestra nada.
    final String? stateLabel = isBreak
        ? l10n.focusBreakTime
        : (isStrict ? l10n.focusRestrictedMode : null);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhaseSwitcher(
          phase: isBreak ? 'break' : 'focus',
          child: Icon(
            isBreak ? Icons.coffee_rounded : Icons.lock_rounded,
            size: 26,
            color: isBreak ? AppTheme.tertiaryColor : AppTheme.primaryColor,
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: remaining.formatted,
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              remaining.timerFormatted,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 64,
                height: 1.05,
                fontWeight: FontWeight.w600,
                letterSpacing: -1.5,
                color: AppTheme.onSurface,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        PhaseSwitcher(
          phase: isBreak ? 'break' : (isStrict ? 'strict' : 'focus'),
          child: stateLabel == null
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    stateLabel,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: isBreak
                          ? AppTheme.tertiaryColor
                          : AppTheme.onSurfaceVariant,
                    ),
                  ),
                ),
        ),
        if (isPaused) ...[
          const SizedBox(height: 6),
          Text(
            l10n.focusPausedLabel,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: AppTheme.warningColor,
            ),
          ),
        ],
      ],
    );
  }
}

/// Un solo CustomPaint dibuja fondo, pista y progreso; el contenido va como
/// `child` (sin Stack).
class _FocusRing extends StatelessWidget {
  const _FocusRing({
    required this.size,
    required this.fraction,
    required this.child,
  });

  final double size;
  final double fraction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          fraction: fraction.clamp(0.0, 1.0),
          trackColor: AppTheme.surfaceContainerHigh.withValues(alpha: 0.6),
          progressColor: AppTheme.primaryContainer,
          fillColor: AppTheme.primaryColor.withValues(alpha: 0.05),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.trackColor,
    required this.progressColor,
    required this.fillColor,
  });

  final double fraction;
  final Color trackColor;
  final Color progressColor;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 8.0;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide - strokeWidth - 8) / 2;

    // Disco de fondo, ligeramente más pequeño que el anillo.
    canvas.drawCircle(
      center,
      (size.shortestSide - 24) / 2,
      Paint()..color = fillColor,
    );

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);

    final progress = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = progressColor;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * fraction,
      false,
      progress,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction ||
      old.trackColor != trackColor ||
      old.progressColor != progressColor ||
      old.fillColor != fillColor;
}