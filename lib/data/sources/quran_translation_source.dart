import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A translation edition the reader can show under each ayah.
///
/// English (Saheeh International) ships inside the verified Qur'an dataset as
/// [Verse.translation]; the other editions live in bundled JSON assets
/// (`assets/quran/translations_ur.json` and `assets/quran/translations_more.json`)
/// and are loaded lazily by [QuranTranslationSource].
class TranslationEdition {
  const TranslationEdition({
    required this.id,
    required this.name,
    required this.nativeName,
    required this.labelKey,
    required this.languageCode,
  });

  /// Stable identifier stored in [AppSettings.translationEdition].
  final String id;

  /// English display name.
  final String name;

  /// Display name in the edition's own language.
  final String nativeName;

  /// Key resolved through the reading string tables for the UI label.
  final String labelKey;

  /// ISO language code of the translation (`en`, `ur`, `id`, `tr`, `fa`).
  final String languageCode;

  bool get isUrdu => languageCode == 'ur';

  /// Whether the translation is written right-to-left (Urdu and Persian).
  bool get isRtl => languageCode == 'ur' || languageCode == 'fa';

  /// English is bundled with every verse, so it needs no asset lookup.
  bool get isBundled => id == english.id;

  /// Native name of [languageCode], used to group editions in pickers.
  String get languageNativeName => switch (languageCode) {
        'en' => 'English',
        'ur' => 'اردو',
        'id' => 'Bahasa Indonesia',
        'tr' => 'Türkçe',
        'fa' => 'فارسی',
        _ => nativeName,
      };

  /// Asset that stores this edition, or null when it travels with each verse.
  String? get assetPath {
    if (isBundled) return null;
    return languageCode == 'ur'
        ? QuranTranslationSource.urduAssetPath
        : QuranTranslationSource.moreAssetPath;
  }

  static const TranslationEdition english = TranslationEdition(
    id: 'en.sahih',
    name: 'English - Saheeh International',
    nativeName: 'Saheeh International',
    labelKey: 'reading.translationEnglish',
    languageCode: 'en',
  );

  static const TranslationEdition urduJalandhry = TranslationEdition(
    id: 'ur.jalandhry',
    name: 'Urdu - Fateh Muhammad Jalandhari',
    nativeName: 'فتح محمد جالندھری',
    labelKey: 'reading.translationUrJalandhry',
    languageCode: 'ur',
  );

  static const TranslationEdition urduJunagarhi = TranslationEdition(
    id: 'ur.junagarhi',
    name: 'Urdu - Muhammad Junagarhi',
    nativeName: 'محمد جوناگڑھی',
    labelKey: 'reading.translationUrJunagarhi',
    languageCode: 'ur',
  );

  static const TranslationEdition indonesian = TranslationEdition(
    id: 'id.indonesian',
    name: 'Indonesian - Kemenag',
    nativeName: 'Kemenag',
    labelKey: 'reading.translationIndonesian',
    languageCode: 'id',
  );

  static const TranslationEdition turkish = TranslationEdition(
    id: 'tr.diyanet',
    name: 'Turkish - Diyanet',
    nativeName: 'Diyanet',
    labelKey: 'reading.translationTurkish',
    languageCode: 'tr',
  );

  static const TranslationEdition persian = TranslationEdition(
    id: 'fa.ansarian',
    name: 'Persian - Ansarian',
    nativeName: 'انصاریان',
    labelKey: 'reading.translationPersian',
    languageCode: 'fa',
  );

  static const List<TranslationEdition> all = <TranslationEdition>[
    english,
    urduJalandhry,
    urduJunagarhi,
    indonesian,
    turkish,
    persian,
  ];

  /// Language codes in listing order, without duplicates.
  static List<String> get languageCodes {
    final seen = <String>{};
    return <String>[
      for (final edition in all)
        if (seen.add(edition.languageCode)) edition.languageCode,
    ];
  }

  /// Every edition of [languageCode], in listing order.
  static List<TranslationEdition> forLanguage(String languageCode) => all
      .where((edition) => edition.languageCode == languageCode)
      .toList(growable: false);

  /// The matching edition, or null for an unknown id.
  static TranslationEdition? byId(String? id) {
    for (final edition in all) {
      if (edition.id == id) return edition;
    }
    return null;
  }

  /// The matching edition, falling back to English for unknown or stale ids.
  static TranslationEdition resolve(String? id) => byId(id) ?? english;
}

/// Decodes a translation asset into edition id → reference → text.
/// Top-level so it can run in an isolate.
Map<String, Map<String, String>> _decodeTranslations(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return <String, Map<String, String>>{
    for (final entry in decoded.entries)
      entry.key: <String, String>{
        for (final verse in (entry.value as Map<String, dynamic>).entries)
          verse.key: verse.value?.toString() ?? '',
      },
  };
}

/// Parses off the main isolate where isolates are available.
///
/// Web has no isolates, so it parses inline. Debug builds (including widget
/// tests) also stay inline: the test binding's fake clock never delivers the
/// isolate's completion message.
Future<Map<String, Map<String, String>>> _decodeTranslationsAsync(Uint8List bytes) {
  if (kIsWeb || kDebugMode) {
    return Future<Map<String, Map<String, String>>>.value(_decodeTranslations(bytes));
  }
  return compute(_decodeTranslations, bytes);
}

/// Lazily loads the bundled translations, once per asset, caching the result.
///
/// English translations are not stored here: they travel with each
/// [Verse.translation] in the verified dataset.
class QuranTranslationSource {
  QuranTranslationSource({AssetBundle? assetBundle})
      : _bundle = assetBundle ?? rootBundle;

  /// Urdu editions (Jalandhry, Junagarhi).
  static const String urduAssetPath = 'assets/quran/translations_ur.json';

  /// Indonesian, Turkish and Persian editions.
  static const String moreAssetPath = 'assets/quran/translations_more.json';

  /// Original single-asset name, kept for existing callers.
  static const String assetPath = urduAssetPath;

  final AssetBundle _bundle;
  final Map<String, Map<String, Map<String, String>>> _data =
      <String, Map<String, Map<String, String>>>{};
  final Map<String, Future<void>> _loading = <String, Future<void>>{};

  /// Whether at least one translation asset has been decoded.
  bool get loaded => _data.isNotEmpty;

  /// Whether the asset behind [editionId] is already decoded.
  bool isLoaded(String editionId) {
    final path = TranslationEdition.byId(editionId)?.assetPath;
    return path != null && _data.containsKey(path);
  }

  /// Loads the Urdu translation asset on first use; later calls are no-ops.
  Future<void> load() => _loadAsset(urduAssetPath);

  /// Loads the extra-languages asset on first use; later calls are no-ops.
  Future<void> loadMore() => _loadAsset(moreAssetPath);

  /// Loads whatever asset [editionId] lives in (no-op for English/unknown ids).
  Future<void> ensureLoaded(String editionId) {
    final path = TranslationEdition.byId(editionId)?.assetPath;
    return path == null ? Future<void>.value() : _loadAsset(path);
  }

  Future<void> _loadAsset(String path) {
    if (_data.containsKey(path)) return Future<void>.value();
    return _loading[path] ??= _load(path);
  }

  Future<void> _load(String path) async {
    try {
      final raw = await _bundle.load(path);
      _data[path] = await _decodeTranslationsAsync(Uint8List.sublistView(raw));
    } finally {
      _loading.remove(path);
    }
  }

  /// Translation of [reference] (`surah:ayah`) for [editionId], or null when
  /// the asset is not loaded yet or the edition/verse is not bundled.
  String? translation(String editionId, String reference) {
    final path = TranslationEdition.byId(editionId)?.assetPath;
    if (path != null) return _data[path]?[editionId]?[reference];
    for (final translations in _data.values) {
      final text = translations[editionId]?[reference];
      if (text != null) return text;
    }
    return null;
  }
}
