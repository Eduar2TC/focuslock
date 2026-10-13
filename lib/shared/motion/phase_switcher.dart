import 'package:flutter/material.dart';

/// Cross-fades (with a short downward drift) between children keyed by a
/// logical phase, such as the timer's focus ↔ break handoff.
///
/// The inner child must be identified by [phase]: while [phase] stays equal,
/// re-builds of [child] (for example a ticking countdown text) do NOT
/// restart the transition, because the [KeyedSubtree] keeps its key. Only a
/// real phase change triggers the swap.
///
/// Honors the system "reduce motion" setting by rendering the child without
/// any transition.
class PhaseSwitcher extends StatelessWidget {
  const PhaseSwitcher({
    super.key,
    required this.phase,
    required this.child,
    this.duration = const Duration(milliseconds: 280),
  });

  final Object phase;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return child;
    }
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.18),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey<Object>(phase), child: child),
    );
  }
}
