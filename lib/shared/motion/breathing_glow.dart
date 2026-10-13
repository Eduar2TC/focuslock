import 'package:flutter/material.dart';

/// A slowly "breathing" radial gradient glow.
///
/// The decorative circles placed behind the dashboard cards animate a very
/// slow scale/opacity drift so canvases no longer feel frozen, while staying
/// far below anything that could distract from the content.
///
/// Wrap usage in a [RepaintBoundary-equivalent `Stack` clipping] context: the
/// glow repaints on its own layer and only repaints this widget.
class BreathingGlow extends StatefulWidget {
  const BreathingGlow({
    super.key,
    required this.colors,
    this.radius = 0.8,
    this.stops,
    this.duration = const Duration(milliseconds: 9000),
    this.maxScale = 1.06,
    this.minOpacity = 0.7,
  });

  final List<Color> colors;
  final double radius;

  /// Optional gradient color stops, forwarded to the [RadialGradient].
  final List<double>? stops;

  /// Long duration keeps the motion slow and calm.
  final Duration duration;

  final double maxScale;

  /// Lowest alpha multiplier reached at the bottom of the breath.
  final double minOpacity;

  @override
  State<BreathingGlow> createState() => _BreathingGlowState();
}

class _BreathingGlowState extends State<BreathingGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _breath;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
    _breath = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  /// `MediaQuery.maybeDisableAnimationsOf` depends on an inherited widget,
  /// which can only be read from the build cycle, not from `initState`.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(BreathingGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  void _start() {
    // Honor the user's system "reduce motion" setting: render statically.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _controller.repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _breath,
      builder: (context, child) {
        final scale = 1.0 + (_breath.value * (widget.maxScale - 1.0));
        final opacity =
            widget.minOpacity + ((1.0 - widget.minOpacity) * _breath.value);
        return Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: Opacity(
            opacity: opacity,
            child: child,
          ),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: widget.colors,
            radius: widget.radius,
            stops: widget.stops,
            center: Alignment.center,
          ),
        ),
      ),
    );
  }
}
