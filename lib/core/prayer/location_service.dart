/// Device location for prayer times and the Qibla compass.
///
/// Wraps geolocator's permission flow and degrades gracefully: the UI always
/// offers manual city/coordinate entry when the device cannot help.
library;

import 'package:geolocator/geolocator.dart';

import 'worship_store.dart';

/// Outcome of a location request.
enum LocationStatus {
  granted,
  denied,
  permanentlyDenied,
  servicesDisabled,
  unsupported,
  error,
}

class LocationResult {
  const LocationResult(this.status, {this.location, this.message});

  final LocationStatus status;
  final PrayerLocation? location;
  final String? message;

  bool get isSuccess => status == LocationStatus.granted && location != null;
}

/// Asks the platform for the current position, with a manual-entry fallback.
class PrayerLocationService {
  const PrayerLocationService();

  /// Requests permission (when needed) and reads the current position.
  ///
  /// [label] is the display name stored with the location, e.g. "My location"
  /// in the active UI language.
  Future<LocationResult> currentLocation({required String label}) async {
    try {
      final servicesEnabled = await Geolocator.isLocationServiceEnabled();
      if (!servicesEnabled) {
        return const LocationResult(LocationStatus.servicesDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(LocationStatus.permanentlyDenied);
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult(LocationStatus.denied);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationResult(
        LocationStatus.granted,
        location: PrayerLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          label: label,
        ),
      );
    } on Object catch (error) {
      return LocationResult(LocationStatus.error, message: error.toString());
    }
  }

  /// Opens the platform location settings (used after a permanent denial).
  Future<bool> openSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } on Object {
      return false;
    }
  }
}
