import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Wraps a [child] with a subtle press-to-scale microinteraction.
///
/// El efecto visual y el háptico usan eventos de puntero (funcionan aunque
/// el hijo tenga su propio botón), pero se cancelan si el dedo se mueve más
/// de [_moveTolerance], para no dispararse al iniciar un scroll.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Scale applied while pressed. Keep close to 1.0 to stay subtle.
  final double pressedScale;

  /// When false, tapping and the scale effect are disabled.
  final bool enabled;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  static const double _moveTolerance = 10;

  late final AnimationController _controller;
  late final Animation<double> _scale;

  Offset? _downPosition;
  bool _moved = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 110),
      reverseDuration: const Duration(milliseconds: 180),
      vsync: this,
      value: 0,
    );
    _scale = Tween<double>(begin: 1, end: widget.pressedScale).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press(bool pressed) {
    if (!widget.enabled) return;
    // Honor the user's system-level "reduce motion" setting.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    pressed ? _controller.forward() : _controller.reverse();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!widget.enabled || event.buttons != kPrimaryButton) return;
    _downPosition = event.position;
    _moved = false;
    _press(true);
  }

  void _onPointerMove(PointerMoveEvent event) {
    final start = _downPosition;
    if (start == null || _moved) return;
    if ((event.position - start).distance > _moveTolerance) {
      _moved = true;
      _press(false);
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    final wasTap = _downPosition != null && !_moved;
    _downPosition = null;
    _press(false);
    if (wasTap && widget.enabled && widget.onTap != null) {
      HapticFeedback.selectionClick();
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _downPosition = null;
    _press(false);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.onTap != null;

    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerCancel,
          child: widget.child,
        ),
      ),
    );
  }
}