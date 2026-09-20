/// Shared motion primitives so entrance/feedback animation feels the same across all three
/// shells, and so reduced-motion accessibility is handled once instead of per screen.
library;

import 'package:flutter/material.dart';

/// True when the user has "reduce motion" on (iOS Settings, Android "Remove animations").
/// Every animated widget in this file checks this and degrades to an instant, static state.
bool prefersReducedMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Fades and slides a child in on first build. Wrap list items in this (with [index] driving a
/// small stagger) to turn a static list into one that visibly populates, without wiring an
/// AnimationController per screen.
class KFadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration baseDelay;
  final Duration duration;
  final double offsetY;

  const KFadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.baseDelay = const Duration(milliseconds: 40),
    this.duration = const Duration(milliseconds: 320),
    this.offsetY = 14,
  });

  @override
  State<KFadeSlideIn> createState() => _KFadeSlideInState();
}

class _KFadeSlideInState extends State<KFadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: Offset(0, widget.offsetY / 100), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery is only safe to read once the widget's InheritedWidget dependencies are
    // established, which happens after initState — see Flutter's dependOnInheritedWidgetOfExactType
    // contract. Only start the animation once so a later, unrelated dependency change (e.g. a
    // theme switch) doesn't replay the entrance animation.
    if (_started) return;
    _started = true;
    if (prefersReducedMotion(context)) {
      _controller.value = 1;
    } else {
      final delay = widget.baseDelay * widget.index.clamp(0, 12);
      Future.delayed(delay, () {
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
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Cross-fades between [child] and whatever it was before, keyed by [value]. Use for swapping
/// loading→content, or between two states of the same visual slot (e.g. a status chip changing
/// color/label) so the change reads as a transition rather than an abrupt replace.
class KCrossFade extends StatelessWidget {
  final Widget child;
  final Object? value;
  final Duration duration;

  const KCrossFade({super.key, required this.child, this.value, this.duration = const Duration(milliseconds: 220)});

  @override
  Widget build(BuildContext context) {
    final reduceMotion = prefersReducedMotion(context);
    return AnimatedSwitcher(
      duration: reduceMotion ? Duration.zero : duration,
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
      child: KeyedSubtree(key: ValueKey(value ?? child.key ?? child.hashCode), child: child),
    );
  }
}

/// Animates a numeric value change (queue position, earnings, item counts) by counting through
/// the intermediate values instead of jumping — makes live updates (WebSocket ticks, refreshes)
/// feel connected rather than like a re-render.
class KAnimatedNumber extends StatefulWidget {
  final num value;
  final TextStyle? style;
  final String Function(num) format;
  final Duration duration;

  const KAnimatedNumber({
    super.key,
    required this.value,
    this.style,
    this.format = _defaultFormat,
    this.duration = const Duration(milliseconds: 500),
  });

  static String _defaultFormat(num v) => v.round().toString();

  @override
  State<KAnimatedNumber> createState() => _KAnimatedNumberState();
}

class _KAnimatedNumberState extends State<KAnimatedNumber> {
  late num _previous = widget.value;

  @override
  void didUpdateWidget(covariant KAnimatedNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _previous = oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (prefersReducedMotion(context)) {
      return Text(widget.format(widget.value), style: widget.style);
    }
    return TweenAnimationBuilder<double>(
      key: ValueKey(widget.value),
      tween: Tween(begin: _previous.toDouble(), end: widget.value.toDouble()),
      duration: widget.duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => Text(widget.format(animated), style: widget.style),
    );
  }
}

/// A pressable scale-down effect for tappable cards/tiles that don't already use [InkWell]'s
/// ripple (e.g. a custom-shaped card where a ripple would look wrong). Provides the same
/// "this responded to my touch" feedback InkWell gives for free elsewhere.
class KPressableScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;

  const KPressableScale({super.key, required this.child, this.onTap, this.scaleDown = 0.97});

  @override
  State<KPressableScale> createState() => _KPressableScaleState();
}

class _KPressableScaleState extends State<KPressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.scaleDown : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
