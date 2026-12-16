import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/date_utils.dart';
import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/location_service.dart';
import '../../../core/prayer/prayer_times.dart';
import '../../../core/prayer/worship_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';

/// Localised label for a prayer.
String prayerLabel(BuildContext context, Prayer prayer) =>
    context.worship('worship.prayer.${prayer.name}');

/// Twelve-hour clock with a localised AM/PM marker, e.g. `5:41 صبح`.
String formatPrayerClock(BuildContext context, DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final suffix = time.hour < 12 ? context.worship('worship.am') : context.worship('worship.pm');
  return '$hour:$minute $suffix';
}

/// `HH:mm` used in the dense monthly table (Latin digits in both languages).
String formatTableTime(DateTime time) => formatTime(time);

/// "02:15:07 left" with the shared clock formatter.
String countdownLabel(BuildContext context, Duration remaining) {
  final safe = remaining.isNegative ? Duration.zero : remaining;
  return context.worship('worship.timeLeft', <String, String>{'time': formatClock(safe)});
}

String monthName(BuildContext context, int month) => context.worship('worship.month.$month');

/// "42 days until Ramadan" (or "begins tomorrow"), localised.
String ramadanCountdownLabel(BuildContext context, int? days) {
  if (days == null) return context.worship('worship.ramadan.approximate');
  if (days <= 1) return context.worship('worship.ramadan.untilOne');
  return context.worship('worship.ramadan.until', <String, String>{'days': '$days'});
}

String nightsLabel(BuildContext context, int count) => context.worship(
      count == 1 ? 'worship.ramadan.nightsOne' : 'worship.ramadan.nightsCount',
      <String, String>{'count': '$count'},
    );

String rakahsLabel(BuildContext context, int count) => context.worship(
      count == 1 ? 'worship.ramadan.rakahsOne' : 'worship.ramadan.rakahsCount',
      <String, String>{'count': '$count'},
    );

/// `15 January 2026` with localised month names.
String formatWorshipDate(BuildContext context, DateTime date) =>
    '${date.day} ${monthName(context, date.month)} ${date.year}';

IconData prayerIcon(Prayer prayer) => switch (prayer) {
      Prayer.fajr => Icons.nights_stay_rounded,
      Prayer.sunrise => Icons.wb_twilight_rounded,
      Prayer.dhuhr => Icons.wb_sunny_rounded,
      Prayer.asr => Icons.wb_cloudy_rounded,
      Prayer.maghrib => Icons.nightlight_round,
      Prayer.isha => Icons.dark_mode_rounded,
    };

/// Message shown after a location attempt, or null on success.
String? locationStatusMessage(BuildContext context, LocationStatus? status) => switch (status) {
      null || LocationStatus.granted => null,
      LocationStatus.denied => context.worship('worship.settings.locationDenied'),
      LocationStatus.permanentlyDenied => context.worship('worship.settings.locationPermanentlyDenied'),
      LocationStatus.servicesDisabled => context.worship('worship.settings.locationServicesDisabled'),
      LocationStatus.unsupported || LocationStatus.error => context.worship('worship.settings.locationUnavailable'),
    };

/// Small circular glyph used on Worship cards.
class WorshipGlyphBadge extends StatelessWidget {
  const WorshipGlyphBadge({super.key, required this.glyph, this.size = 40});

  final NoorGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
      ),
      child: Center(
        child: NoorIcon(
          glyph,
          size: size * 0.52,
          color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
          strokeWidth: 1.6,
        ),
      ),
    );
  }
}

/// A tappable Worship feature tile.
class WorshipFeatureCard extends StatelessWidget {
  const WorshipFeatureCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.glyph,
    this.icon,
    this.trailing,
    this.gradient,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final NoorGlyph? glyph;
  final IconData? icon;
  final Widget? trailing;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return SoftCard(
      onTap: onTap,
      gradient: gradient,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (glyph != null) WorshipGlyphBadge(glyph: glyph!),
              if (icon != null)
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
                  ),
                  child: Icon(
                    icon,
                    size: 21,
                    color: noor.isDark ? noor.accent : NoorColors.emeraldDeep,
                  ),
                ),
              const Spacer(),
              trailing ?? Icon(Icons.arrow_forward_rounded, size: 18, color: theme.colorScheme.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 3),
          Text(subtitle, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// The next prayer with a live countdown. Handles both the "location missing"
/// prompt and the regular display.
class NextPrayerCard extends StatefulWidget {
  const NextPrayerCard({
    super.key,
    required this.controller,
    this.showLocationActions = true,
  });

  final WorshipController controller;
  final bool showLocationActions;

  @override
  State<NextPrayerCard> createState() => _NextPrayerCardState();
}

class _NextPrayerCardState extends State<NextPrayerCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      widget.controller.refreshIfStale();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _locate() async {
    final status = await widget.controller.locate(label: context.worship('worship.hub.myLocation'));
    if (!mounted) return;
    final message = locationStatusMessage(context, status);
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final controller = widget.controller;
    final now = DateTime.now();
    final next = controller.nextPrayerAt(now);
    final location = controller.location;

    if (next == null) {
      return SoftCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                NoorIcon(NoorGlyph.dome, size: 22, color: noor.goldInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.worship('worship.hub.setLocation'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(context.worship('worship.hub.setLocationBody'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: controller.locating ? null : _locate,
                  icon: controller.locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(context.worship('worship.settings.useLocation')),
                ),
                OutlinedButton.icon(
                  onPressed: () => showManualLocationDialog(context, controller),
                  icon: const Icon(Icons.location_city_rounded, size: 18),
                  label: Text(context.worship('worship.settings.manualLocation')),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final remaining = next.at.difference(now);
    return SoftCard(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: noor.heroGradient,
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: noor.gold.withValues(alpha: 0.16),
                ),
                child: Icon(prayerIcon(next.prayer), size: 21, color: noor.goldInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.worship('worship.hub.nextPrayer'),
                      style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 0.6),
                    ),
                    Text(
                      prayerLabel(context, next.prayer),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontFamily: NoorFonts.heading,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    formatPrayerClock(context, next.at),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    countdownLabel(context, remaining),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: noor.goldInk,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (location != null) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Icon(Icons.place_outlined, size: 15, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    '${location.label} · ${location.coordinates}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                if (widget.showLocationActions)
                  TextButton(
                    onPressed: () => showManualLocationDialog(context, controller),
                    style: TextButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(context.worship('worship.hub.location')),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Dialog for typing a city label and coordinates when the device cannot
/// provide a location.
Future<void> showManualLocationDialog(BuildContext context, WorshipController controller) async {
  final city = TextEditingController(text: controller.location?.label ?? '');
  final latitude = TextEditingController(text: controller.location?.latitude.toStringAsFixed(4) ?? '');
  final longitude = TextEditingController(text: controller.location?.longitude.toStringAsFixed(4) ?? '');
  String? error;

  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            final theme = Theme.of(context);
            return AlertDialog(
              title: Text(context.worship('worship.settings.manualLocation')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    TextField(
                      controller: city,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: context.worship('worship.settings.city'),
                        prefixIcon: const Icon(Icons.location_city_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: latitude,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: context.worship('worship.settings.latitude'),
                        hintText: '21.4225',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: longitude,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      decoration: InputDecoration(
                        labelText: context.worship('worship.settings.longitude'),
                        hintText: '39.8262',
                      ),
                    ),
                    if (error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(error!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(context.worship('worship.settings.cancel')),
                ),
                FilledButton(
                  onPressed: () async {
                    final lat = double.tryParse(latitude.text.trim());
                    final lng = double.tryParse(longitude.text.trim());
                    if (lat == null || lng == null || lat < -90 || lat > 90 || lng < -180 || lng > 180) {
                      setState(() => error = context.worship('worship.settings.invalidCoordinates'));
                      return;
                    }
                    await controller.setManualLocation(
                      latitude: lat,
                      longitude: lng,
                      label: city.text,
                    );
                    if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                  },
                  child: Text(context.worship('worship.settings.save')),
                ),
              ],
            );
          },
        );
      },
    );
  } finally {
    city.dispose();
    latitude.dispose();
    longitude.dispose();
  }
}
