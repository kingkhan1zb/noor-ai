import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// A dhikr preset: a phrase with an optional target for one round.
enum TasbihPreset {
  subhanAllah('worship.tasbih.subhanAllah', 'سُبْحَانَ اللَّهِ', 33),
  alhamdulillah('worship.tasbih.alhamdulillah', 'الْحَمْدُ لِلَّهِ', 33),
  allahuAkbar('worship.tasbih.allahuAkbar', 'اللَّهُ أَكْبَرُ', 34),
  free('worship.tasbih.free', 'ذِكْر', 0);

  const TasbihPreset(this.labelKey, this.arabic, this.target);

  final String labelKey;
  final String arabic;

  /// Counts per round, or 0 for a free count.
  final int target;
}

/// Offline Tasbih counter: tap to count, long-press to reset. The count is
/// saved in SharedPreferences.
class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  static const String _presetKey = 'noor_tasbih_preset';
  static const String _countKey = 'noor_tasbih_count';
  static const String _cyclesKey = 'noor_tasbih_cycles';

  SharedPreferences? _prefs;
  TasbihPreset _preset = TasbihPreset.subhanAllah;
  int _count = 0;
  int _cycles = 0;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      final preset = prefs.getInt(_presetKey) ?? 0;
      _preset = TasbihPreset.values[preset.clamp(0, TasbihPreset.values.length - 1)];
      _count = prefs.getInt(_countKey) ?? 0;
      _cycles = prefs.getInt(_cyclesKey) ?? 0;
      _loaded = true;
    });
  }

  Future<void> _persist() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final preset = _preset.index;
    final count = _count;
    final cycles = _cycles;
    await prefs.setInt(_presetKey, preset);
    await prefs.setInt(_countKey, count);
    await prefs.setInt(_cyclesKey, cycles);
  }

  void _increment() {
    if (!_loaded) return;
    final target = _preset.target;
    var completed = false;
    setState(() {
      if (target > 0 && _count >= target) {
        // A finished round: the next tap starts a new one.
        _count = 1;
      } else {
        _count++;
        if (target > 0 && _count >= target) {
          _cycles++;
          completed = true;
        }
      }
    });
    HapticFeedback.lightImpact();
    if (completed) {
      HapticFeedback.mediumImpact();
      _showCycleMessage(target);
    }
    _persist();
  }

  void _showCycleMessage(int target) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            context.worship('worship.tasbih.cycleDone', <String, String>{'target': '$target'}),
          ),
        ),
      );
  }

  void _selectPreset(TasbihPreset preset) {
    if (preset == _preset) return;
    setState(() {
      _preset = preset;
      _count = 0;
      _cycles = 0;
    });
    _persist();
  }

  Future<void> _confirmReset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.worship('worship.tasbih.resetQuestion')),
        content: Text(dialogContext.worship('worship.tasbih.resetBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(dialogContext.worship('worship.settings.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(dialogContext.worship('worship.tasbih.reset')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _count = 0;
      _cycles = 0;
    });
    _persist();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.worship('worship.tasbih.resetDone'))));
  }

  String _cyclesLabel(BuildContext context) => context.worship(
        _cycles == 1 ? 'worship.tasbih.cycleOne' : 'worship.tasbih.cycles',
        <String, String>{'count': '$_cycles'},
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = _preset.target;
    final progress = target > 0 ? (_count / target).clamp(0.0, 1.0) : (_count % 100) / 100;

    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.tasbih.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.worship('worship.tasbih.subtitle'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            _CounterCard(
              count: _count,
              target: target,
              progress: progress,
              arabic: _preset.arabic,
              cycles: _cycles,
              cyclesLabel: _cyclesLabel(context),
              onTap: _increment,
              onLongPress: _confirmReset,
            ),
            const SizedBox(height: 10),
            Text(
              context.worship('worship.tasbih.tapHint'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            SectionHeader(title: context.worship('worship.tasbih.dhikr')),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final preset in TasbihPreset.values)
                  ChoiceChip(
                    label: Text(context.worship(preset.labelKey)),
                    selected: preset == _preset,
                    onSelected: (_) => _selectPreset(preset),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: _confirmReset,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(context.worship('worship.tasbih.reset')),
                ),
                const Spacer(),
                if (target > 0)
                  NoorBadge(label: _cyclesLabel(context), glyph: NoorGlyph.beads),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.cloud_off_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(context.worship('worship.tasbih.saved'), style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.count,
    required this.target,
    required this.progress,
    required this.arabic,
    required this.cycles,
    required this.cyclesLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final int count;
  final int target;
  final double progress;
  final String arabic;
  final int cycles;
  final String cyclesLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final beads = target > 0 ? target : 33;
    final filled = target > 0 ? count : count % beads;

    return GestureDetector(
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: SoftCard(
        onTap: onTap,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: noor.heroGradient,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        child: Column(
          children: <Widget>[
            SizedBox(
              width: 246,
              height: 246,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TasbihRingPainter(
                        progress: progress,
                        beads: beads,
                        filled: filled,
                        accent: noor.accent,
                        gold: noor.gold,
                        track: theme.colorScheme.outline.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        arabic,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: NoorFonts.arabicHeading,
                          fontSize: 22,
                          height: 1.6,
                          color: noor.goldInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        key: ValueKey<int>(cycles),
                        tween: Tween<double>(begin: 1.16, end: 1.0),
                        duration: const Duration(milliseconds: 360),
                        curve: Curves.easeOutBack,
                        builder: (context, scale, child) =>
                            Transform.scale(scale: scale, child: child),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            fontFamily: NoorFonts.heading,
                            fontSize: 62,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            color: theme.colorScheme.onSurface,
                            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        target > 0 ? '$count / $target' : context.worship('worship.tasbih.freeHint'),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (target > 0)
              NoorBadge(label: cyclesLabel, glyph: NoorGlyph.beads, tint: noor.goldInk)
            else
              NoorBadge(
                label: context.worship('worship.tasbih.free'),
                glyph: NoorGlyph.star8,
              ),
          ],
        ),
      ),
    );
  }
}

/// The ring plus a circle of beads that fill as the count grows.
class _TasbihRingPainter extends CustomPainter {
  const _TasbihRingPainter({
    required this.progress,
    required this.beads,
    required this.filled,
    required this.accent,
    required this.gold,
    required this.track,
  });

  final double progress;
  final int beads;
  final int filled;
  final Color accent;
  final Color gold;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    if (progress > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: math.pi * 1.5,
            colors: <Color>[accent, gold, accent],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
    }

    final beadRadius = radius + 11;
    for (var i = 0; i < beads; i++) {
      final angle = -math.pi / 2 + 2 * math.pi * i / beads;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * beadRadius;
      final isFilled = i < filled;
      canvas.drawCircle(
        point,
        isFilled ? 3.0 : 2.2,
        Paint()..color = isFilled ? gold : track,
      );
    }
  }

  @override
  bool shouldRepaint(_TasbihRingPainter old) =>
      old.progress != progress ||
      old.filled != filled ||
      old.beads != beads ||
      old.accent != accent ||
      old.gold != gold ||
      old.track != track;
}
