/// Pure-Dart prayer time calculation.
///
/// Implements the standard astronomical equations used by prayer time
/// services: solar declination and equation of time from the low-precision
/// solar position, hour angles for the sun's altitude at each prayer, the
/// Hanafi/Shafi Asr shadow ratio and a high-latitude night adjustment.
///
/// This file deliberately has no Flutter or plugin imports so it can be unit
/// tested on the Dart VM. Times are computed for a civil date and a UTC offset,
/// then returned as local [DateTime] values.
library;

import 'dart:math' as math;

/// The five prayers plus sunrise, in the order they occur during the day.
enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

extension PrayerInfo on Prayer {
  /// English label. The UI localises this through `worship_strings.dart`.
  String get label => switch (this) {
        Prayer.fajr => 'Fajr',
        Prayer.sunrise => 'Sunrise',
        Prayer.dhuhr => 'Dhuhr',
        Prayer.asr => 'Asr',
        Prayer.maghrib => 'Maghrib',
        Prayer.isha => 'Isha',
      };

  /// Sunrise is informational, not a prayer.
  bool get isPrayer => this != Prayer.sunrise;
}

/// Widely used calculation conventions.
enum PrayerCalculationMethod {
  muslimWorldLeague('Muslim World League', 18.0, 17.0),
  islamicSocietyOfNorthAmerica('Islamic Society of North America', 15.0, 15.0),
  egyptianGeneralAuthority('Egyptian General Authority', 19.5, 17.5),
  universityOfIslamicSciencesKarachi('University of Islamic Sciences, Karachi', 18.0, 18.0),
  ummAlQura('Umm al-Qura, Makkah', 18.5, null, ishaMinutesAfterMaghrib: 90);

  const PrayerCalculationMethod(
    this.label,
    this.fajrAngle,
    this.ishaAngle, {
    this.ishaMinutesAfterMaghrib,
  });

  final String label;
  final double fajrAngle;
  final double? ishaAngle;

  /// When set, Isha is this many minutes after Maghrib instead of an angle.
  final int? ishaMinutesAfterMaghrib;
}

/// Asr shadow ratio: Shafi (and Maliki/Hanbali) use 1, Hanafi uses 2.
enum AsrMadhab { shafi, hanafi }

extension AsrMadhabInfo on AsrMadhab {
  int get shadowFactor => this == AsrMadhab.hanafi ? 2 : 1;
}

/// How Fajr/Isha are adjusted when the sun never reaches the required angle
/// (high latitudes, summer/winter).
enum HighLatitudeRule {
  /// No explicit adjustment. When the twilight angle is never reached, the
  /// angle-based portion of the night is used as a safe fallback.
  none,

  /// The prayer is placed at most halfway through the night.
  middleOfNight,

  /// The prayer is placed at most one seventh into the night.
  seventhOfNight,

  /// The night is split in proportion to the twilight angle.
  angleBased,
}

/// Prayer times for a single civil day, as local [DateTime] values.
class PrayerTimes {
  PrayerTimes({required this.date, required Map<Prayer, DateTime> times})
      : _times = Map<Prayer, DateTime>.unmodifiable(times);

  /// The civil date (local midnight) these times belong to.
  final DateTime date;
  final Map<Prayer, DateTime> _times;

  DateTime timeOf(Prayer prayer) => _times[prayer]!;

  DateTime get fajr => timeOf(Prayer.fajr);
  DateTime get sunrise => timeOf(Prayer.sunrise);
  DateTime get dhuhr => timeOf(Prayer.dhuhr);
  DateTime get asr => timeOf(Prayer.asr);
  DateTime get maghrib => timeOf(Prayer.maghrib);
  DateTime get isha => timeOf(Prayer.isha);

  /// Entries in day order.
  List<MapEntry<Prayer, DateTime>> get ordered => <MapEntry<Prayer, DateTime>>[
        for (final prayer in Prayer.values) MapEntry<Prayer, DateTime>(prayer, timeOf(prayer)),
      ];

  /// The prayer (or sunrise) whose time is the latest one at or before [now].
  Prayer? currentAt(DateTime now) {
    Prayer? current;
    for (final prayer in Prayer.values) {
      if (!timeOf(prayer).isAfter(now)) current = prayer;
    }
    return current;
  }

  /// The next entry later than [now] on this day, or null after Isha.
  MapEntry<Prayer, DateTime>? nextAfter(DateTime now) {
    for (final prayer in Prayer.values) {
      final time = timeOf(prayer);
      if (time.isAfter(now)) return MapEntry<Prayer, DateTime>(prayer, time);
    }
    return null;
  }

  @override
  String toString() => 'PrayerTimes($date, ${_times.map((key, value) => MapEntry(key.name, value))})';
}

/// Computes [PrayerTimes] for a location, date and UTC offset.
class PrayerTimeCalculator {
  const PrayerTimeCalculator({
    this.method = PrayerCalculationMethod.muslimWorldLeague,
    this.madhab = AsrMadhab.shafi,
    this.highLatitudeRule = HighLatitudeRule.angleBased,
  });

  final PrayerCalculationMethod method;
  final AsrMadhab madhab;
  final HighLatitudeRule highLatitudeRule;

  /// The sun's apparent altitude at sunrise/sunset, including refraction and
  /// the solar radius.
  static const double sunriseAltitude = -0.833;

  /// Computes one day of prayer times.
  ///
  /// [date] supplies the civil year/month/day; [utcOffset] defaults to the
  /// local offset of [date]. [latitude] is positive north, [longitude] positive
  /// east.
  PrayerTimes compute({
    required DateTime date,
    required double latitude,
    required double longitude,
    Duration? utcOffset,
    PrayerCalculationMethod? methodOverride,
    AsrMadhab? madhabOverride,
    HighLatitudeRule? highLatitudeOverride,
  }) {
    if (latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude', 'must be between -90 and 90');
    }
    if (longitude < -180 || longitude > 180) {
      throw ArgumentError.value(longitude, 'longitude', 'must be between -180 and 180');
    }
    final calculationMethod = methodOverride ?? method;
    final asrMadhab = madhabOverride ?? madhab;
    final latitudeRule = highLatitudeOverride ?? highLatitudeRule;
    // Use the offset at noon: on DST transition days this matches every
    // prayer after the early-morning clock change.
    final offset = utcOffset ?? DateTime(date.year, date.month, date.day, 12).timeZoneOffset;
    final offsetHours = offset.inMinutes / 60.0;

    final jd = _julianDate(date.year, date.month, date.day);
    // Evaluate the sun at local solar noon: this keeps the declination and
    // equation of time accurate for the day even at extreme longitudes.
    final jdNoon = jd + (12 - longitude / 15) / 24;
    final sun = _sunPosition(jdNoon);
    final declination = sun.declination;

    final dhuhr = _fixHour(12 + offsetHours - longitude / 15 - sun.equationOfTime);
    var sunriseHour = dhuhr - _hourAngle(sunriseAltitude, latitude, declination);
    var maghribHour = dhuhr + _hourAngle(sunriseAltitude, latitude, declination);

    // Polar day/night: the sun may not cross the horizon at all. Fall back to
    // the nearest latitude that has a defined sunrise/sunset for an estimate.
    if (sunriseHour.isNaN || maghribHour.isNaN) {
      final fallbackLatitude = _nearestLatitude(latitude, declination);
      final halfDay = _hourAngle(sunriseAltitude, fallbackLatitude, declination);
      sunriseHour = dhuhr - halfDay;
      maghribHour = dhuhr + halfDay;
    }

    final asrAltitude = _deg(
      math.atan(1 / (asrMadhab.shadowFactor + math.tan(_rad((latitude - declination).abs())))),
    );
    final asrHour = dhuhr + _hourAngle(asrAltitude, latitude, declination);

    var fajrHour = dhuhr - _hourAngle(-calculationMethod.fajrAngle, latitude, declination);
    var ishaHour = calculationMethod.ishaMinutesAfterMaghrib != null
        ? maghribHour + calculationMethod.ishaMinutesAfterMaghrib! / 60
        : dhuhr + _hourAngle(-(calculationMethod.ishaAngle ?? 17.0), latitude, declination);

    // Night length from sunset to the next sunrise, in hours.
    var nightMaghrib = maghribHour;
    while (nightMaghrib < sunriseHour) {
      nightMaghrib += 24;
    }
    final night = sunriseHour + 24 - nightMaghrib;

    fajrHour = _adjustForHighLatitude(
      time: fajrHour,
      base: sunriseHour,
      angle: calculationMethod.fajrAngle,
      night: night,
      rule: latitudeRule,
      beforeBase: true,
    );
    if (calculationMethod.ishaMinutesAfterMaghrib == null) {
      ishaHour = _adjustForHighLatitude(
        time: ishaHour,
        base: maghribHour,
        angle: calculationMethod.ishaAngle ?? 17.0,
        night: night,
        rule: latitudeRule,
        beforeBase: false,
      );
    }

    final times = <Prayer, DateTime>{
      Prayer.fajr: _asDateTime(date, fajrHour),
      Prayer.sunrise: _asDateTime(date, sunriseHour),
      Prayer.dhuhr: _asDateTime(date, dhuhr),
      Prayer.asr: _asDateTime(date, asrHour),
      Prayer.maghrib: _asDateTime(date, maghribHour),
      Prayer.isha: _asDateTime(date, ishaHour),
    };
    return PrayerTimes(date: DateTime(date.year, date.month, date.day), times: times);
  }

  /// Every day of a month, for the monthly table.
  List<PrayerTimes> computeMonth({
    required int year,
    required int month,
    required double latitude,
    required double longitude,
    Duration? utcOffset,
  }) {
    final days = DateTime(year, month + 1, 0).day;
    return <PrayerTimes>[
      for (var day = 1; day <= days; day++)
        compute(
          date: DateTime(year, month, day),
          latitude: latitude,
          longitude: longitude,
          utcOffset: utcOffset,
        ),
    ];
  }

  double _adjustForHighLatitude({
    required double time,
    required double base,
    required double angle,
    required double night,
    required HighLatitudeRule rule,
    required bool beforeBase,
  }) {
    final portion = _nightPortion(rule, angle, night);
    final diff = beforeBase ? base - time : time - base;
    if (time.isNaN || diff.isNaN || diff > portion) {
      return beforeBase ? base - portion : base + portion;
    }
    return time;
  }

  double _nightPortion(HighLatitudeRule rule, double angle, double night) {
    switch (rule) {
      case HighLatitudeRule.middleOfNight:
        return night / 2;
      case HighLatitudeRule.seventhOfNight:
        return night / 7;
      case HighLatitudeRule.angleBased:
      case HighLatitudeRule.none:
        // `none` still needs a fallback when the angle is never reached.
        return angle / 60 * night;
    }
  }

  /// Finds the closest latitude toward the equator where the sun rises/sets.
  double _nearestLatitude(double latitude, double declination) {
    final sign = latitude.isNegative ? -1.0 : 1.0;
    for (var step = 0; step <= 90; step++) {
      final candidate = (latitude.abs() - step).clamp(0.0, 90.0);
      final hourAngle = _hourAngle(sunriseAltitude, sign * candidate, declination);
      if (!hourAngle.isNaN) return sign * candidate;
    }
    return 0;
  }

  static DateTime _asDateTime(DateTime date, double hours) {
    final normalized = _fixHour(hours);
    final totalMinutes = (normalized * 60).round();
    // Passing the minutes through the constructor resolves the civil wall time
    // (including DST rules) instead of adding an absolute duration.
    return DateTime(date.year, date.month, date.day, 0, totalMinutes);
  }

  /// Julian date at 0h UT for a Gregorian date.
  static double _julianDate(int year, int month, int day) {
    var y = year;
    var m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floorToDouble();
    final b = 2 - a + (a / 4).floorToDouble();
    return (365.25 * (y + 4716)).floorToDouble() +
        (30.6001 * (m + 1)).floorToDouble() +
        day +
        b -
        1524.5;
  }

  static _SunPosition _sunPosition(double julianDate) {
    final d = julianDate - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * d);
    final q = _fixAngle(280.459 + 0.98564736 * d);
    final l = _fixAngle(q + 1.915 * math.sin(_rad(g)) + 0.020 * math.sin(_rad(2 * g)));
    final e = 23.439 - 0.00000036 * d;
    final rightAscension = _deg(math.atan2(math.cos(_rad(e)) * math.sin(_rad(l)), math.cos(_rad(l)))) / 15;
    final declination = _deg(math.asin(math.sin(_rad(e)) * math.sin(_rad(l))));
    var equationOfTime = q / 15 - _fixHour(rightAscension);
    if (equationOfTime > 12) {
      equationOfTime -= 24;
    } else if (equationOfTime < -12) {
      equationOfTime += 24;
    }
    return _SunPosition(declination: declination, equationOfTime: equationOfTime);
  }

  /// Hour angle, in hours, for the sun reaching [altitude] degrees.
  /// Returns NaN when the sun never reaches that altitude that day.
  static double _hourAngle(double altitude, double latitude, double declination) {
    final cosHourAngle = (math.sin(_rad(altitude)) -
            math.sin(_rad(latitude)) * math.sin(_rad(declination))) /
        (math.cos(_rad(latitude)) * math.cos(_rad(declination)));
    if (cosHourAngle.isNaN || cosHourAngle > 1 || cosHourAngle < -1) return double.nan;
    return _deg(math.acos(cosHourAngle)) / 15;
  }

  static double _fixAngle(double angle) {
    final value = angle % 360;
    return value < 0 ? value + 360 : value;
  }

  static double _fixHour(double hours) {
    final value = hours % 24;
    return value < 0 ? value + 24 : value;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  static double _deg(double radians) => radians * 180 / math.pi;
}

class _SunPosition {
  const _SunPosition({required this.declination, required this.equationOfTime});

  final double declination;
  final double equationOfTime;
}
