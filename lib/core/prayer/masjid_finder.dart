/// Nearby masjid discovery helpers.
///
/// Pure parsing, distance and bearing logic plus the Overpass query. The
/// screen asks the existing location service for permission, fetches from the
/// free OpenStreetMap Overpass API with the existing `http` package, and opens
/// directions with `url_launcher`. No new package or API key is involved.
///
/// No Flutter imports, so it runs on the Dart VM in unit tests.
library;

import 'dart:convert';
import 'dart:math' as math;

/// Public Overpass endpoint. It is a shared community service with usage
/// limits; calls are kept to one small radius query per user action.
const String overpassEndpoint = 'https://overpass-api.de/api/interpreter';

/// Default search radius.
const int masjidSearchRadiusMeters = 5000;

/// A place of worship returned by Overpass.
class Masjid {
  const Masjid({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  /// `type/id`, stable across responses.
  final String id;

  /// May be empty when OpenStreetMap has no name.
  final String name;
  final double latitude;
  final double longitude;
}

/// A masjid with its distance and direction from the user.
class RankedMasjid {
  const RankedMasjid({required this.masjid, required this.distanceKm, required this.bearing});

  final Masjid masjid;
  final double distanceKm;

  /// Initial bearing in degrees, 0 = north, clockwise.
  final double bearing;
}

/// Parses an Overpass JSON response. Nodes use `lat`/`lon`; ways and
/// relations use `center`. Duplicates and invalid coordinates are dropped.
List<Masjid> parseOverpass(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const <Masjid>[];
  }
  if (decoded is! Map<String, dynamic>) return const <Masjid>[];
  final elements = decoded['elements'];
  if (elements is! List) return const <Masjid>[];

  final seen = <String>{};
  final masjids = <Masjid>[];
  for (final element in elements) {
    if (element is! Map) continue;
    final type = element['type'] as String? ?? 'node';
    final rawId = element['id'];
    if (rawId == null) continue;
    final id = '$type/$rawId';
    if (!seen.add(id)) continue;
    final center = element['center'];
    final latitude = (element['lat'] as num?)?.toDouble() ??
        (center is Map ? (center['lat'] as num?)?.toDouble() : null);
    final longitude = (element['lon'] as num?)?.toDouble() ??
        (center is Map ? (center['lon'] as num?)?.toDouble() : null);
    if (latitude == null || longitude == null) continue;
    if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) continue;
    final tags = element['tags'];
    final name = tags is Map ? (tags['name'] as String? ?? '').trim() : '';
    masjids.add(
      Masjid(id: id, name: name, latitude: latitude, longitude: longitude),
    );
  }
  return masjids;
}

/// Great-circle distance in kilometres.
double masjidDistanceKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Initial bearing in degrees (0 = north, clockwise).
double masjidBearingDegrees(double lat1, double lon1, double lat2, double lon2) {
  final dLon = _radians(lon2 - lon1);
  final y = math.sin(dLon) * math.cos(_radians(lat2));
  final x = math.cos(_radians(lat1)) * math.sin(_radians(lat2)) -
      math.sin(_radians(lat1)) * math.cos(_radians(lat2)) * math.cos(dLon);
  return (_degrees(math.atan2(y, x)) + 360) % 360;
}

/// Sorts masjids nearest first and attaches distance and bearing.
List<RankedMasjid> rankMasjids(
  List<Masjid> masjids, {
  required double latitude,
  required double longitude,
}) {
  final ranked = <RankedMasjid>[
    for (final masjid in masjids)
      RankedMasjid(
        masjid: masjid,
        distanceKm: masjidDistanceKm(latitude, longitude, masjid.latitude, masjid.longitude),
        bearing: masjidBearingDegrees(latitude, longitude, masjid.latitude, masjid.longitude),
      ),
  ]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  return ranked;
}

/// The Overpass query for Muslim places of worship around a point.
String masjidOverpassQuery({
  required double latitude,
  required double longitude,
  int radiusMeters = masjidSearchRadiusMeters,
}) {
  final lat = latitude.toStringAsFixed(6);
  final lon = longitude.toStringAsFixed(6);
  final radius = radiusMeters.clamp(100, 50000);
  final selector = '["amenity"="place_of_worship"]["religion"="muslim"](around:$radius,$lat,$lon);';
  return '[out:json][timeout:25];('
      'node$selector'
      'way$selector'
      'relation$selector'
      ');out center;';
}

/// A maps link that opens turn-by-turn directions to the coordinates.
String masjidDirectionsUrl(double latitude, double longitude) =>
    'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude';

double _radians(double degrees) => degrees * math.pi / 180;

double _degrees(double radians) => radians * 180 / math.pi;
