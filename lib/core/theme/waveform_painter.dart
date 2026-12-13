import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// A calm, layered sound-wave motif used behind contemplative screens and in
/// the audio / recitation surfaces.
///
/// The painter is deliberately cheap: a handful of stroked sine paths. Layers
/// alternate between [color] and [secondaryColor] so the wave reads as emerald
/// and gold in one pass.
class WaveformPainter extends CustomPainter {
  const WaveformPainter({
    required this.color,
    this.opacity = 0.18,
    this.phase = 0,
    this.secondaryColor,
    this.layers = 5,
    this.amplitude = 1,
    this.strokeWidth = 1.2,
  });

  final Color color;
  final double opacity;
  final double phase;
  final Color? secondaryColor;
  final int layers;
  final double amplitude;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final gold = secondaryColor ?? color;
    final count = layers < 1 ? 1 : layers;

    for (var line = 0; line < count; line++) {
      final layerColor = line.isOdd ? gold : color;
      final paint = Paint()
        ..color = layerColor.withValues(alpha: opacity * (1 - line * 0.12))
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final path = Path();
      final lineAmplitude = (10 + line * 7.0) * amplitude;
      final baseline = size.height * (0.18 + (line / count) * 0.64);
      for (var x = 0.0; x <= size.width; x += 6) {
        final y = baseline +
            math.sin((x / 74) + phase + line * 0.55) * lineAmplitude * 0.35 +
            math.sin((x / 29) + phase * 0.7) * (lineAmplitude * 0.12);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(WaveformPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.phase != phase ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.layers != layers ||
      oldDelegate.amplitude != amplitude ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// A compact, animated wave used by audio bars. It only animates while
/// [active] and never when the platform asks for reduced motion.
class AnimatedWaveform extends StatefulWidget {
  const AnimatedWaveform({
    super.key,
    required this.color,
    this.secondaryColor,
    this.active = false,
    this.height = 34,
    this.opacity = 0.85,
    this.layers = 3,
    this.strokeWidth = 1.6,
  });

  final Color color;
  final Color? secondaryColor;
  final bool active;
  final double height;
  final double opacity;
  final int layers;
  final double strokeWidth;

  @override
  State<AnimatedWaveform> createState() => _AnimatedWaveformState();
}

class _AnimatedWaveformState extends State<AnimatedWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(AnimatedWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.active && !reduceMotion) {
      if (!_controller.isAnimating) _controller.repeat();
    } else {
      _controller.stop();
      _controller.value = 0.18;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: WaveformPainter(
            color: widget.color,
            secondaryColor: widget.secondaryColor,
            opacity: widget.opacity,
            phase: _controller.value * math.pi * 2,
            layers: widget.layers,
            strokeWidth: widget.strokeWidth,
            amplitude: widget.active ? 1.15 : 0.7,
          ),
        ),
      ),
    );
  }
}

class WaveformBackground extends StatelessWidget {
  const WaveformBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: WaveformPainter(
                color: noor.accent,
                secondaryColor: noor.gold,
                opacity: noor.isDark ? 0.10 : 0.07,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
