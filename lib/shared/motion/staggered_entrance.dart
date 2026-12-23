import 'package:flutter/material.dart';

/// Fade-in + slide-up entrance for list children, orchestrated with a delay
/// proportional to the child's [index] inside an [OrderedList].
///
/// Each item animates independently with its own short-lived controller, so
/// one widget never owns the whole page re-layout. The stagger comes from
/// waiting an [interval] before starting the controller.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    required this.index,
    this.duration = const Duration(milliseconds: 420),
    this.interval = const Duration(milliseconds: 80),
    this.slideDistance = 14,
  });

  final Widget child;

  /// Position of this item in the list. `0` starts immediately, `i` waits
  /// [interval] * i.
  final int index;

  final Duration duration;
  final Duration interval;

  /// Vertical offset at the beginning of the animation, in logical pixels.
  /// Keep small (10–18) so the entrance reads as a drift, not a jump.
  final double slideDistance;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: widget.duration,
      vsync: this,
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<double>(begin: widget.slideDistance, end: 0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  /// `MediaQuery.maybeDisableAnimationsOf` depends on an inherited widget,
  /// which can only be read from the build cycle, not from `initState`.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      // Honor the user's system "reduce motion" setting.
      _controller.value = 1;
    } else {
      Future<void>.delayed(widget.interval * widget.index, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final began = !_controller.isDismissed;
        return Transform.translate(
          offset: Offset(0, _slide.value),
          child: Opacity(
            // Once fully done, stay at 1 regardless of tiny controller lag.
            opacity: began ? _fade.value : 0,
            child: Offstage(offstage: _controller.isDismissed, child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}
