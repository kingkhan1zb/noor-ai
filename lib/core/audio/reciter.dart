/// A Qur'an reciter whose recitations are streamed from the Islamic Network
/// CDN (EveryAyah editions, 128 kbps).
class Reciter {
  const Reciter({
    required this.id,
    required this.name,
    required this.arabicName,
    required this.editionId,
  });

  /// Stable, filesystem-safe identifier used for preferences and the offline
  /// cache directory.
  final String id;

  /// English display name.
  final String name;

  /// Arabic display name.
  final String arabicName;

  /// Islamic Network edition identifier, e.g. `ar.alafasy`.
  final String editionId;

  /// Streams one ayah at 128 kbps.
  ///
  /// [globalAyahNumber] is the 1-based ayah number across the whole Qur'an
  /// (the `globalNumber` carried by each verse in the bundled dataset).
  String ayahUrl(int globalAyahNumber) =>
      'https://cdn.islamic.network/quran/audio/128/$editionId/$globalAyahNumber.mp3';

  static const String defaultId = 'alafasy';

  static const List<Reciter> all = <Reciter>[
    Reciter(
      id: 'alafasy',
      name: 'Mishary Alafasy',
      arabicName: 'مشاري راشد العفاسي',
      editionId: 'ar.alafasy',
    ),
    Reciter(
      id: 'mahermuaiqly',
      name: 'Maher Al Muaiqly',
      arabicName: 'ماهر المعيقلي',
      editionId: 'ar.mahermuaiqly',
    ),
    Reciter(
      id: 'abdulbasitmurattal',
      name: 'Abdul Basit (Murattal)',
      arabicName: 'عبد الباسط عبد الصمد (مرتل)',
      editionId: 'ar.abdulbasitmurattal',
    ),
    Reciter(
      id: 'husary',
      name: 'Mahmoud Khalil Al-Husary',
      arabicName: 'محمود خليل الحصري',
      editionId: 'ar.husary',
    ),
  ];

  static Reciter get defaultReciter => all.first;

  /// Returns the matching reciter, or null for an unknown [id].
  static Reciter? byId(String id) {
    for (final reciter in all) {
      if (reciter.id == id) return reciter;
    }
    return null;
  }

  /// Returns the reciter for [id], falling back to the default for unknown or
  /// missing values (for example a stale stored preference).
  static Reciter resolve(String? id) => byId(id ?? defaultId) ?? defaultReciter;
}
