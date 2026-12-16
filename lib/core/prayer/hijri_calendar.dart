/// Gregorian <-> Hijri conversion using the arithmetic (Kuwaiti) algorithm.
///
/// The Islamic calendar is lunar: a month lasts 29 or 30 days and a year is
/// 354 or 355 days. This implementation is pure Dart, deterministic and works
/// offline for any date. Because the real month start depends on the local
/// moon sighting (and printed calendars use tables such as Umm al-Qura), it
/// can differ by a day from a local calendar; the UI labels it as an estimate.
library;

/// A date in the Islamic (Hijri) calendar.
///
/// [month] is 1-based (1 = Muharram) and [day] is 1-based.
class HijriDate implements Comparable<HijriDate> {
  const HijriDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// Convenience factory mirroring [HijriCalendar.fromGregorian].
  factory HijriDate.fromGregorian(DateTime date) => HijriCalendar.fromGregorian(date);

  /// Days in this month (29 or 30).
  int get monthLength => HijriCalendar.monthLength(year, month);

  /// English transliteration of the month, e.g. `Rajab`.
  String get monthNameEnglish => HijriCalendar.monthNameEnglish(month);

  /// Arabic name of the month, e.g. `رجب`.
  String get monthNameArabic => HijriCalendar.monthNameArabic(month);

  /// Weekday with the [DateTime] convention: 1 = Monday … 7 = Sunday.
  int get weekday => toGregorian().weekday;

  /// The same day as a Gregorian [DateTime] (local midnight).
  DateTime toGregorian() => HijriCalendar.toGregorian(this);

  @override
  int compareTo(HijriDate other) {
    final byYear = year.compareTo(other.year);
    if (byYear != 0) return byYear;
    final byMonth = month.compareTo(other.month);
    if (byMonth != 0) return byMonth;
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is HijriDate && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'HijriDate($year-$month-$day)';
}

/// Static conversion helpers between the Gregorian and Hijri calendars.
class HijriCalendar {
  const HijriCalendar._();

  /// English transliterations of the twelve months.
  static const List<String> englishMonths = <String>[
    'Muharram',
    'Safar',
    'Rabi al-Awwal',
    'Rabi al-Thani',
    'Jumada al-Awwal',
    'Jumada al-Thani',
    'Rajab',
    'Sha’ban',
    'Ramadan',
    'Shawwal',
    'Dhu al-Qi’dah',
    'Dhu al-Hijjah',
  ];

  /// Arabic names of the twelve months.
  static const List<String> arabicMonths = <String>[
    'محرّم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوّال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  /// The Hijri date containing [date] (time of day is ignored).
  static HijriDate fromGregorian(DateTime date) {
    final jd = _gregorianToJulianDay(date.year, date.month, date.day);
    var year = ((30 * (jd - _islamicEpoch) + 10646) / 10631).floor();
    while (_hijriToJulianDay(year, 1, 1) > jd) {
      year--;
    }
    while (_hijriToJulianDay(year + 1, 1, 1) <= jd) {
      year++;
    }
    var month = 1;
    while (month < 12 && _hijriToJulianDay(year, month + 1, 1) <= jd) {
      month++;
    }
    final day = jd - _hijriToJulianDay(year, month, 1) + 1;
    return HijriDate(year, month, day);
  }

  /// The Gregorian day (local midnight) of [date].
  static DateTime toGregorian(HijriDate date) {
    final fields = _julianDayToGregorian(_hijriToJulianDay(date.year, date.month, date.day));
    return DateTime(fields[0], fields[1], fields[2]);
  }

  /// Days in a Hijri month: 29 or 30.
  static int monthLength(int year, int month) =>
      _monthStartJulianDay(year, month + 1) - _monthStartJulianDay(year, month);

  /// A Hijri year is leap when Dhu al-Hijjah has 30 days (355-day year).
  static bool isLeapYear(int year) => monthLength(year, 12) == 30;

  /// English month name for a 1-based [month].
  static String monthNameEnglish(int month) => englishMonths[_monthIndex(month)];

  /// Arabic month name for a 1-based [month].
  static String monthNameArabic(int month) => arabicMonths[_monthIndex(month)];

  // Arithmetic (Kuwaiti) calendar. Julian day of 1 Muharram 1 AH is 1948440.

  static const int _islamicEpoch = 1948440;

  static int _monthStartJulianDay(int year, int month) {
    var y = year;
    var m = month;
    while (m < 1) {
      m += 12;
      y--;
    }
    while (m > 12) {
      m -= 12;
      y++;
    }
    return _hijriToJulianDay(y, m, 1);
  }

  static int _hijriToJulianDay(int year, int month, int day) =>
      ((11 * year + 3) ~/ 30) +
      354 * year +
      30 * month -
      ((month - 1) ~/ 2) +
      day +
      _islamicEpoch -
      385;

  static int _gregorianToJulianDay(int year, int month, int day) {
    final a = ((14 - month) / 12).floor();
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) / 5).floor() +
        365 * y +
        (y / 4).floor() -
        (y / 100).floor() +
        (y / 400).floor() -
        32045;
  }

  static List<int> _julianDayToGregorian(int julianDay) {
    final a = julianDay + 32044;
    final b = ((4 * a + 3) / 146097).floor();
    final c = a - ((146097 * b) / 4).floor();
    final d = ((4 * c + 3) / 1461).floor();
    final e = c - ((1461 * d) / 4).floor();
    final m = ((5 * e + 2) / 153).floor();
    final day = e - ((153 * m + 2) / 5).floor() + 1;
    final month = m + 3 - 12 * (m / 10).floor();
    final year = 100 * b + d - 4800 + (m / 10).floor();
    return <int>[year, month, day];
  }

  static int _monthIndex(int month) {
    if (month < 1 || month > 12) {
      throw RangeError.range(month, 1, 12, 'month');
    }
    return month - 1;
  }
}
