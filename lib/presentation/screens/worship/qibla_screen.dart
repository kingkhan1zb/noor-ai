import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/qibla.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'prayer_times_screen.dart';

/// Compass dial pointing at the Kaaba, with a bearing-only fallback when the
/// device has no magnetometer.
class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key, required this.controller});

  final WorshipController controller;

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  StreamSubscription<CompassEvent>? _subscription;
  double? _heading;
  bool _sensorUnavailable = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    try {
      final events = FlutterCompass.events;
      if (events == null) {
        _sensorUnavailable = true;
        return;
      }
      _subscription = events.listen(
        (event) {
          if (!mounted) return;
          final heading = event.heading;
          setState(() {
            _heading = heading;
            if (heading != null) _sensorUnavailable = false;
          });
        },
        onError: (Object _) {
          if (mounted) setState(() => _sensorUnavailable = true);
        },
        onDone: () {
          if (mounted && _heading == null) setState(() => _sensorUnavailable = true);
        },
      );
    } on Object {
      _sensorUnavailable = true;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final location = widget.controller.location;
    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.qibla.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 560,
        child: location == null
            ? SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.worship('worship.qibla.noLocation'), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PrayerTimesScreen(controller: widget.controller),
                        ),
                      ),
                      icon: const Icon(Icons.schedule_rounded, size: 18),
                      label: Text(context.worship('worship.hub.prayerCard')),
                    ),
                  ],
                ),
              )
            : _QiblaBody(
                latitude: location.latitude,
                longitude: location.longitude,
                heading: _heading,
                sensorUnavailable: _sensorUnavailable,
                gold: noor.gold,
                accent: noor.accent,
                muted: theme.colorScheme.onSurfaceVariant,
                textDirection: Directionality.of(context),
              ),
      ),
    );
  }
}

class _QiblaBody extends StatelessWidget {
  const _QiblaBody({
    required this.latitude,
    required this.longitude,
    required this.heading,
    required this.sensorUnavailable,
    required this.gold,
    required this.accent,
    required this.muted,
    required this.textDirection,
  });

  final double latitude;
  final double longitude;
  final double? heading;
  final bool sensorUnavailable;
  final Color gold;
  final Color accent;
  final Color muted;
  final TextDirection textDirection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final bearing = qiblaBearing(latitude, longitude);
    final distance = distanceToKaabaKm(latitude, longitude);
    final currentHeading = heading ?? 0;
    final difference = bearingDifference(currentHeading, bearing);
    final aligned = heading != null && difference.abs() <= 8;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SoftCard(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            children: <Widget>[
              Text(
                context.worship('worship.qibla.heading'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final size = math.min(constraints.maxWidth, 300.0);
                  return Center(
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: CustomPaint(
                        painter: _QiblaDialPainter(
                          heading: currentHeading,
                          qiblaBearing: bearing,
                          gold: gold,
                          accent: accent,
                          muted: muted,
                          textDirection: textDirection,
                          showNeedle: heading != null,
                          aligned: aligned,
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              Text(
                context.worship('worship.qibla.bearing', <String, String>{
                  'degrees': bearing.toStringAsFixed(0),
                }),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                context.worship('worship.qibla.distance', <String, String>{
                  'km': distance.toStringAsFixed(0),
                }),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
              if (heading != null) ...<Widget>[
                const SizedBox(height: 10),
                NoorBadge(
                  label: aligned
                      ? context.worship('worship.qibla.aligned')
                      : context.worship('worship.qibla.turn', <String, String>{
                          'degrees': difference.abs().toStringAsFixed(0),
                        }),
                  glyph: noor.isDark ? NoorGlyph.star8 : NoorGlyph.crescent,
                  tint: aligned ? accent : gold,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                sensorUnavailable ? Icons.explore_off_rounded : Icons.info_outline_rounded,
                size: 19,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  sensorUnavailable
                      ? context.worship('worship.qibla.noSensor')
                      : context.worship('worship.qibla.calibration'),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QiblaDialPainter extends CustomPainter {
  const _QiblaDialPainter({
    required this.heading,
    required this.qiblaBearing,
    required this.gold,
    required this.accent,
    required this.muted,
    required this.textDirection,
    required this.showNeedle,
    required this.aligned,
  });

  final double heading;
  final double qiblaBearing;
  final Color gold;
  final Color accent;
  final Color muted;
  final TextDirection textDirection;
  final bool showNeedle;
  final bool aligned;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = gold.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      center,
      radius * 0.70,
      Paint()
        ..color = muted.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    final tickPaint = Paint()
      ..color = muted.withValues(alpha: 0.55)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (var angle = 0; angle < 360; angle += 5) {
      final display = angle - heading;
      final major = angle % 30 == 0;
      canvas.drawLine(
        _point(center, display, radius * (major ? 0.90 : 0.945)),
        _point(center, display, radius * 0.985),
        tickPaint,
      );
    }

    const cardinals = <String, double>{'N': 0, 'E': 90, 'S': 180, 'W': 270};
    for (final entry in cardinals.entries) {
      final position = _point(center, entry.value - heading, radius * 0.80);
      final isNorth = entry.key == 'N';
      final painter = TextPainter(
        text: TextSpan(
          text: entry.key,
          style: TextStyle(
            fontFamily: NoorFonts.body,
            fontSize: isNorth ? 15 : 12.5,
            fontWeight: FontWeight.w700,
            color: isNorth ? gold : muted,
          ),
        ),
        textDirection: textDirection,
      )..layout();
      painter.paint(canvas, position - Offset(painter.width / 2, painter.height / 2));
      painter.dispose();
    }

    final qiblaDisplay = qiblaBearing - heading;
    canvas.drawLine(
      center,
      _point(center, qiblaDisplay, radius * 0.86),
      Paint()
        ..color = gold.withValues(alpha: aligned ? 0.85 : 0.5)
        ..strokeWidth = aligned ? 3 : 2
        ..strokeCap = StrokeCap.round,
    );

    // Kaaba marker: a gold diamond with a small dot.
    final marker = _point(center, qiblaDisplay, radius * 0.86);
    final side = radius * 0.10;
    final diamond = Path()
      ..moveTo(marker.dx, marker.dy - side / 2)
      ..lineTo(marker.dx + side / 2, marker.dy)
      ..lineTo(marker.dx, marker.dy + side / 2)
      ..lineTo(marker.dx - side / 2, marker.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = gold);
    canvas.drawCircle(marker, side * 0.14, Paint()..color = accent);

    if (showNeedle) {
      final needle = Path()
        ..moveTo(center.dx, center.dy - radius * 0.60)
        ..lineTo(center.dx - radius * 0.045, center.dy + radius * 0.06)
        ..lineTo(center.dx + radius * 0.045, center.dy + radius * 0.06)
        ..close();
      canvas.drawPath(needle, Paint()..color = accent);
    }
    canvas.drawCircle(center, radius * 0.035, Paint()..color = accent);
  }

  Offset _point(Offset center, double angleDegrees, double radius) {
    final radians = (angleDegrees - 90) * math.pi / 180;
    return center + Offset(math.cos(radians), math.sin(radians)) * radius;
  }

  @override
  bool shouldRepaint(_QiblaDialPainter old) =>
      old.heading != heading ||
      old.qiblaBearing != qiblaBearing ||
      old.gold != gold ||
      old.accent != accent ||
      old.muted != muted ||
      old.showNeedle != showNeedle ||
      old.aligned != aligned;
}
