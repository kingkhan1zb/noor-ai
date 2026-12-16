import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase3_strings.dart';
import '../../../core/prayer/location_service.dart';
import '../../../core/prayer/masjid_finder.dart';
import '../../../core/prayer/worship_store.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'worship_widgets.dart';

/// Nearby masjid finder.
///
/// Location comes from the existing prayer location service (with its
/// permission flow). Masjids are read from the free OpenStreetMap Overpass API
/// through the existing `http` package, and directions open with
/// `url_launcher`. No map tile service or API key is used: the sketch is drawn
/// locally from bearing and distance.
class MasjidScreen extends StatefulWidget {
  const MasjidScreen({super.key});

  @override
  State<MasjidScreen> createState() => _MasjidScreenState();
}

class _MasjidScreenState extends State<MasjidScreen> {
  PrayerLocation? _location;
  List<RankedMasjid> _masjids = const <RankedMasjid>[];
  bool _loading = false;
  String? _error;

  Future<void> _find() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await const PrayerLocationService().currentLocation(
        label: context.p3('masjid.myLocation'),
      );
      if (!mounted) return;
      final location = result.location;
      if (!result.isSuccess || location == null) {
        final message = locationStatusMessage(context, result.status) ??
            context.p3('masjid.error');
        setState(() {
          _loading = false;
          _error = message;
        });
        return;
      }
      final query = masjidOverpassQuery(
        latitude: location.latitude,
        longitude: location.longitude,
      );
      final response = await http.post(Uri.parse(overpassEndpoint), body: <String, String>{'data': query});
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _loading = false;
          _error = context.p3('masjid.error');
        });
        return;
      }
      final ranked = rankMasjids(
        parseOverpass(response.body),
        latitude: location.latitude,
        longitude: location.longitude,
      );
      setState(() {
        _location = location;
        _masjids = ranked;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = context.p3('masjid.error');
      });
    }
  }

  Future<void> _directions(RankedMasjid ranked) async {
    final uri = Uri.parse(
      masjidDirectionsUrl(ranked.masjid.latitude, ranked.masjid.longitude),
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No maps app: the coordinates remain visible on the card.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.p3('masjid.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: noor.gold.withValues(alpha: 0.16),
                        ),
                        child: NoorIcon(NoorGlyph.dome, size: 23, color: noor.goldInk),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(context.p3('masjid.title'), style: theme.textTheme.titleMedium),
                            Text(context.p3('masjid.mapNote'), style: theme.textTheme.labelSmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _loading ? null : _find,
                    icon: const Icon(Icons.my_location_rounded, size: 18),
                    label: Text(context.p3('masjid.find')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  children: <Widget>[
                    CircularProgressIndicator(),
                    SizedBox(height: 10),
                    Text('…'),
                  ],
                ),
              )
            else if (_error != null)
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _find,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(context.strings.t('worship.retry')),
                    ),
                  ],
                ),
              )
            else if (_location != null) ...<Widget>[
              SoftCard(
                padding: const EdgeInsets.all(10),
                child: SizedBox(
                  height: 220,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(NoorRadii.small),
                    child: CustomPaint(
                      painter: _MasjidMapPainter(
                        masjids: _masjids,
                        background: theme.colorScheme.surfaceContainerLow,
                        grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                        user: noor.goldInk,
                        place: theme.colorScheme.primary,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.p3('masjid.attribution'),
                style: theme.textTheme.labelSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              if (_masjids.isEmpty)
                SoftCard(
                  child: Text(
                    context.p3('masjid.none'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              else
                for (final ranked in _masjids) ...<Widget>[
                  _MasjidCard(ranked: ranked, onDirections: () => _directions(ranked)),
                  const SizedBox(height: 8),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

class _MasjidCard extends StatelessWidget {
  const _MasjidCard({required this.ranked, required this.onDirections});

  final RankedMasjid ranked;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final name = ranked.masjid.name.isEmpty
        ? context.p3('masjid.unnamed')
        : ranked.masjid.name;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
            ),
            child: NoorIcon(NoorGlyph.dome, size: 20, color: noor.goldInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  '${ranked.distanceKm.toStringAsFixed(1)} km · '
                  '${ranked.masjid.latitude.toStringAsFixed(5)}, ${ranked.masjid.longitude.toStringAsFixed(5)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onDirections,
            icon: const Icon(Icons.directions_outlined, size: 17),
            label: Text(context.p3('masjid.directions')),
          ),
        ],
      ),
    );
  }
}

/// North-up sketch: the user at the centre, masjids at their bearing and
/// relative distance. Not a geographic map and not to scale.
class _MasjidMapPainter extends CustomPainter {
  _MasjidMapPainter({
    required this.masjids,
    required this.background,
    required this.grid,
    required this.user,
    required this.place,
  });

  final List<RankedMasjid> masjids;
  final Color background;
  final Color grid;
  final Color user;
  final Color place;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = math.min(size.width, size.height) / 2 - 14;
    canvas.drawRect(Offset.zero & size, Paint()..color = background);

    final gridPaint = Paint()
      ..color = grid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final fraction in <double>[0.33, 0.66, 1.0]) {
      canvas.drawCircle(center, maxRadius * fraction, gridPaint);
    }
    canvas.drawLine(Offset(center.dx, center.dy - maxRadius), Offset(center.dx, center.dy + maxRadius), gridPaint);
    canvas.drawLine(Offset(center.dx - maxRadius, center.dy), Offset(center.dx + maxRadius, center.dy), gridPaint);

    // North marker.
    final northPaint = Paint()..color = grid;
    final north = Path()
      ..moveTo(center.dx, center.dy - maxRadius - 8)
      ..lineTo(center.dx - 5, center.dy - maxRadius + 2)
      ..lineTo(center.dx + 5, center.dy - maxRadius + 2)
      ..close();
    canvas.drawPath(north, northPaint);

    final maxKm = masjids.fold<double>(1, (max, item) => math.max(max, item.distanceKm));
    for (final item in masjids) {
      final angle = (item.bearing - 90) * math.pi / 180;
      final radius = (item.distanceKm / maxKm) * maxRadius;
      final point = center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      canvas.drawCircle(point, 4, Paint()..color = place);
      canvas.drawCircle(
        point,
        7,
        Paint()
          ..color = place.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    canvas.drawCircle(center, 6, Paint()..color = user);
    canvas.drawCircle(
      center,
      12,
      Paint()
        ..color = user.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_MasjidMapPainter oldDelegate) =>
      oldDelegate.masjids != masjids ||
      oldDelegate.background != background ||
      oldDelegate.user != user;
}
