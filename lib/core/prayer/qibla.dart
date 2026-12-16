/// Direction of the Qibla and distance to the Kaaba.
///
/// Pure Dart (no plugins), so the bearing can be unit tested and the compass
/// widget only has to deal with the sensor.
library;

import 'dart:math' as math;

/// The Kaaba, Makkah.
const double kaabaLatitude = 21.4225;
const double kaabaLongitude = 39.8262;

/// Mean Earth radius in kilometres.
const double earthRadiusKm = 6371.0088;

/// Initial great-circle bearing, in degrees clockwise from true north, from
/// ([latitude], [longitude]) to the Kaaba.
double qiblaBearing(double latitude, double longitude) {
  final phi1 = _rad(latitude);
  final phi2 = _rad(kaabaLatitude);
  final deltaLambda = _rad(kaabaLongitude - longitude);
  final y = math.sin(deltaLambda);
  final x = math.cos(phi1) * math.tan(phi2) - math.sin(phi1) * math.cos(deltaLambda);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Great-circle distance in kilometres from ([latitude], [longitude]) to the
/// Kaaba (haversine formula).
double distanceToKaabaKm(double latitude, double longitude) {
  final phi1 = _rad(latitude);
  final phi2 = _rad(kaabaLatitude);
  final deltaPhi = _rad(kaabaLatitude - latitude);
  final deltaLambda = _rad(kaabaLongitude - longitude);
  final a = math.sin(deltaPhi / 2) * math.sin(deltaPhi / 2) +
      math.cos(phi1) * math.cos(phi2) * math.sin(deltaLambda / 2) * math.sin(deltaLambda / 2);
  return 2 * earthRadiusKm * math.asin(math.sqrt(a.clamp(0.0, 1.0)));
}

/// Shortest signed difference between two bearings, in degrees (-180, 180].
double bearingDifference(double from, double to) {
  var diff = (to - from) % 360;
  if (diff > 180) diff -= 360;
  if (diff <= -180) diff += 360;
  return diff;
}

double _rad(double degrees) => degrees * math.pi / 180;

double _deg(double radians) => radians * 180 / math.pi;
