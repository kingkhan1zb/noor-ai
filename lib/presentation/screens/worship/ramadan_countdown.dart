import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'prayer_times_screen.dart';
import 'ramadan_reminders.dart';
import 'worship_widgets.dart';

/// Live Suhoor/Iftar countdown for today's fast.
///
/// Uses the prayer times already computed by [WorshipController] (read-only):
/// before Fajr it counts down to the end of Suhoor, between Fajr and Maghrib to
/// Iftar, and after Maghrib to the next Suhoor. The arc fills from Fajr to
/// Maghrib, and the "fasting today" switch is a per-day local log.
class RamadanFastCountdown extends StatefulWidget {
  const RamadanFastCountdown({super.key, required this.controller});

  final WorshipController controller;

  @override
  State<RamadanFastCountdown> createState() => _RamadanFastCountdownState();
}

class _RamadanFastCountdownState extends State<RamadanFastCountdown> {
  Timer? _timer;
  bool _fasting = false;
  String _fastKey = '';

  @override
  void initState() {
    super.initState();
    _loadFastMark();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      widget.controller.refreshIfStale();
      if (dayKey(DateTime.now()) != _fastKey) _loadFastMark();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadFastMark() async {
    final now = DateTime.now();
    _fastKey = dayKey(now);
    final value = await loadRamadanFastMark(now);
    if (!mounted) return;
    setState(() => _fasting = value);
  }

  Future<void> _toggleFast(bool value) async {
    final now = DateTime.now();
    _fastKey = dayKey(now);
    setState(() => _fasting = value);
    await saveRamadanFastMark(now, value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final controller = widget.controller;
    final today = controller.today;
    final tomorrow = controller.tomorrow;
    final now = DateTime.now();

    if (today == null) {
      return SoftCard(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                NoorIcon(NoorGlyph.crescent, size: 20, color: noor.goldInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.worship('worship.ramadan.fastCountdown'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              context.worship('worship.ramadan.noLocationCountdown'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PrayerTimesScreen(controller: controller),
                ),
              ),
              icon: const Icon(Icons.schedule_rounded, size: 18),
              label: Text(context.worship('worship.ramadan.openPrayerTimes')),
            ),
          ],
        ),
      );
    }

    final fajr = today.fajr;
    final maghrib = today.maghrib;
    final tomorrowFajr = tomorrow?.fajr ?? fajr.add(const Duration(days: 1));

    final DateTime target;
    final double progress;
    final String labelKey;
    if (now.isBefore(fajr)) {
      target = fajr;
      progress = 0;
      labelKey = 'worship.ramadan.suhoorEndsIn';
    } else if (now.isBefore(maghrib)) {
      target = maghrib;
      final total = maghrib.difference(fajr).inSeconds;
      final done = now.difference(fajr).inSeconds;
      progress = total <= 0 ? 1 : (done / total).clamp(0.0, 1.0);
      labelKey = 'worship.ramadan.iftarIn';
    } else {
      target = tomorrowFajr;
      progress = 1;
      labelKey = 'worship.ramadan.nextSuhoorIn';
    }
    final remaining = target.difference(now);

    final arc = SizedBox(
      width: 142,
      height: 142,
      child: CustomPaint(
        painter: _FastArcPainter(
          progress: progress,
          track: theme.colorScheme.outline.withValues(alpha: 0.25),
          start: noor.gold,
          end: noor.accent,
          marker: noor.goldInk,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  context.worship(labelKey),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  formatClock(remaining.isNegative ? Duration.zero : remaining),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontFamily: NoorFonts.heading,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          context.worship('worship.ramadan.fastCountdown'),
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            NoorBadge(
              label: '${context.worship('worship.prayer.fajr')} · ${formatPrayerClock(context, fajr)}',
              glyph: NoorGlyph.lantern,
            ),
            NoorBadge(
              label: '${context.worship('worship.prayer.maghrib')} · ${formatPrayerClock(context, maghrib)}',
              glyph: NoorGlyph.crescent,
              tint: noor.goldInk,
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Icon(
              _fasting ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: _fasting ? noor.accent : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.worship('worship.ramadan.fastingToday'),
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    context.worship('worship.ramadan.fastingTodayBody'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(value: _fasting, onChanged: _toggleFast),
          ],
        ),
      ],
    );

    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 330) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(child: arc),
                const SizedBox(height: 12),
                details,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              arc,
              const SizedBox(width: 16),
              Expanded(child: details),
            ],
          );
        },
      ),
    );
  }
}

/// A 270° arc from Fajr to Maghrib with a marker at the current progress.
class _FastArcPainter extends CustomPainter {
  const _FastArcPainter({
    required this.progress,
    required this.track,
    required this.start,
    required this.end,
    required this.marker,
  });

  final double progress;
  final Color track;
  final Color start;
  final Color end;
  final Color marker;

  static const double _startAngle = math.pi * 0.75;
  static const double _sweep = math.pi * 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 5;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final trackPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, _startAngle, _sweep, false, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0) {
      final progressPaint = Paint()
        ..shader = LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: <Color>[start, end],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, _startAngle, _sweep * clamped, false, progressPaint);
    }

    final angle = _startAngle + _sweep * clamped;
    final markerCenter = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawCircle(markerCenter, 5, Paint()..color = marker);
    canvas.drawCircle(markerCenter, 2, Paint()..color = track);
  }

  @override
  bool shouldRepaint(_FastArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.track != track ||
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.marker != marker;
}
