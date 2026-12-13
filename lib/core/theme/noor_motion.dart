import 'dart:math' as math;

import 'package:flutter/material.dart';

/// True when the platform (or the user) asked for reduced motion. Every Noor
/// animation helper honours this.
bool noorReduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A gentle staggered fade + rise used for lists and cards.
class NoorFadeRise extends StatefulWidget {
  const NoorFadeRise({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 520),
    this.offset = 14,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offset;

  @override
  State<NoorFadeRise> createState() => _NoorFadeRiseState();
}

class _NoorFadeRiseState extends State<NoorFadeRise> with SingleTickerProviderStateMixin {
  late final Duration _total = widget.delay + widget.duration;
  late final AnimationController _controller = AnimationController(vsync: this, duration: _total);
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _total.inMicroseconds == 0 ? 0 : widget.delay.inMicroseconds / _total.inMicroseconds,
      1,
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (noorReduceMotion(context)) return widget.child;
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Slow "breathing" scale + glow for a crescent, lantern or the Noor glyph.
class NoorBreathing extends StatefulWidget {
  const NoorBreathing({
    super.key,
    required this.child,
    this.minScale = 0.985,
    this.maxScale = 1.015,
    this.period = const Duration(seconds: 6),
  });

  final Widget child;
  final double minScale;
  final double maxScale;
  final Duration period;

  @override
  State<NoorBreathing> createState() => _NoorBreathingState();
}

class _NoorBreathingState extends State<NoorBreathing> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noorReduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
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
        final t = Curves.easeInOut.transform(_controller.value);
        return Transform.scale(
          scale: widget.minScale + (widget.maxScale - widget.minScale) * t,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// A very slow twinkle for decorative stars. Purely cosmetic.
class NoorTwinkle extends StatefulWidget {
  const NoorTwinkle({
    super.key,
    required this.child,
    this.period = const Duration(seconds: 7),
    this.minOpacity = 0.55,
    this.maxOpacity = 1,
    this.delay = 0,
  });

  final Widget child;
  final Duration period;
  final double minOpacity;
  final double maxOpacity;
  final double delay;

  @override
  State<NoorTwinkle> createState() => _NoorTwinkleState();
}

class _NoorTwinkleState extends State<NoorTwinkle> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noorReduceMotion(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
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
        final wave = (math.sin((_controller.value * math.pi * 2) + widget.delay) + 1) / 2;
        return Opacity(
          opacity: widget.minOpacity + (widget.maxOpacity - widget.minOpacity) * wave,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
