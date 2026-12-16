import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Why a tafsir could not be shown. The UI maps each case to a localized
/// message so the source stays free of presentation strings.
enum TafsirFailure { offline, notFound, empty }

/// Thrown when the tafsir cannot be loaded from the network or the cache.
class TafsirException implements Exception {
  const TafsirException(this.failure);

  final TafsirFailure failure;

  @override
  String toString() => 'TafsirException(${failure.name})';
}

/// A tafsir edition the reader can switch between.
///
/// Editions come from the Quran.com tafsir resource
/// (`https://api.quran.com/api/v4/resources/tafsirs`). The English Ibn Kathir
/// (abridged) edition is the default; the Urdu edition is Bayan ul Quran by
/// Dr. Israr Ahmad.
///
/// Availability was verified against that resource list (and each edition was
/// confirmed with a `by_ayah` request): it serves English, Urdu, Arabic,
/// Bengali, Russian and Kurdish editions only. No Hindi, Indonesian or Turkish
/// tafsir is exposed by the API, so none is defined here rather than shipping
/// an edition that would always fail.
class TafsirEdition {
  const TafsirEdition({
    required this.id,
    required this.nameEn,
    required this.nameNative,
    required this.languageCode,
  });

  /// Quran.com resource id.
  final String id;

  /// English display name.
  final String nameEn;

  /// Display name in the edition's own language and script.
  final String nameNative;

  /// ISO language code of the edition (`en`, `ur`).
  final String languageCode;

  bool get isUrdu => languageCode == 'ur';

  /// Whether the edition is written right-to-left.
  bool get isRtl => languageCode == 'ur' || languageCode == 'ar';

  /// Display name in the requested interface language.
  String name(bool urdu) => urdu && isUrdu ? nameNative : nameEn;

  static const TafsirEdition englishIbnKathir = TafsirEdition(
    id: '169',
    nameEn: 'Ibn Kathir (abridged)',
    nameNative: 'Ibn Kathir (abridged)',
    languageCode: 'en',
  );

  static const TafsirEdition urduBayanUlQuran = TafsirEdition(
    id: '159',
    nameEn: 'Bayan ul Quran',
    nameNative: 'بیان القرآن',
    languageCode: 'ur',
  );

  static const List<TafsirEdition> all = <TafsirEdition>[
    englishIbnKathir,
    urduBayanUlQuran,
  ];
}

/// Loads tafsir for one ayah from the Quran.com API, caching every ayah and
/// edition in [SharedPreferences] so it can be read offline later.
///
/// Cache-first: [load] returns a saved copy immediately when one exists and
/// only touches the network for ayahs that were never opened.
class TafsirSource {
  TafsirSource({http.Client? client, SharedPreferences? preferences})
      : _client = client ?? http.Client() {
    _preferences = preferences;
  }

  /// Quran.com resource id for the English Ibn Kathir (abridged) edition.
  static const String editionId = '169';
  static const String attribution = 'Tafsir Ibn Kathir (abridged) via Quran.com';
  static const Duration requestTimeout = Duration(seconds: 10);
  static const int maxAttempts = 2;

  final http.Client _client;
  SharedPreferences? _preferences;

  /// Cache key for one ayah of one edition. The edition is part of the key so
  /// the English and Urdu tafsir never overwrite each other.
  static String cacheKey(
    int surahNumber,
    int ayahNumber, {
    String edition = editionId,
  }) =>
      'noor_tafsir_${edition}_${surahNumber}_$ayahNumber';

  static Uri ayahUri(
    int surahNumber,
    int ayahNumber, {
    TafsirEdition edition = TafsirEdition.englishIbnKathir,
  }) =>
      Uri.parse(
        'https://api.quran.com/api/v4/tafsirs/${edition.id}/by_ayah/$surahNumber:$ayahNumber',
      );

  /// Public Quran.com page for the ayah, shown as copyable text in the UI
  /// because the app has no URL launcher dependency.
  static String quranComPage(int surahNumber, int ayahNumber) =>
      'https://quran.com/$surahNumber/$ayahNumber';

  Future<SharedPreferences> _prefs() async =>
      _preferences ??= await SharedPreferences.getInstance();

  /// Returns the tafsir for the ayah as readable paragraphs.
  ///
  /// A cached copy wins unless [forceRefresh] is set. Network failures are
  /// retried once, then surfaced as a [TafsirException].
  Future<String> load(
    int surahNumber,
    int ayahNumber, {
    TafsirEdition edition = TafsirEdition.englishIbnKathir,
    bool forceRefresh = false,
  }) async {
    final prefs = await _prefs();
    final key = cacheKey(surahNumber, ayahNumber, edition: edition.id);
    if (!forceRefresh) {
      final cached = prefs.getString(key);
      if (cached != null && cached.trim().isNotEmpty) return cached;
    }
    final text = await _fetch(surahNumber, ayahNumber, edition);
    await prefs.setString(key, text);
    return text;
  }

  /// Cached copy for the ayah, or null when it was never opened online.
  Future<String?> cached(
    int surahNumber,
    int ayahNumber, {
    TafsirEdition edition = TafsirEdition.englishIbnKathir,
  }) async {
    final prefs = await _prefs();
    return prefs.getString(cacheKey(surahNumber, ayahNumber, edition: edition.id));
  }

  Future<String> _fetch(
    int surahNumber,
    int ayahNumber,
    TafsirEdition edition,
  ) async {
    final uri = ayahUri(surahNumber, ayahNumber, edition: edition);
    var failure = TafsirFailure.offline;
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final response = await _client.get(uri).timeout(requestTimeout);
        if (response.statusCode == 404) {
          throw const TafsirException(TafsirFailure.notFound);
        }
        if (response.statusCode == 200) {
          final decoded =
              jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
          final tafsir = decoded['tafsir'] as Map<String, dynamic>?;
          final text = stripHtml(tafsir?['text'] as String? ?? '');
          if (text.isEmpty) {
            throw const TafsirException(TafsirFailure.empty);
          }
          return text;
        }
        failure = TafsirFailure.offline;
      } on TafsirException {
        rethrow;
      } on TimeoutException {
        failure = TafsirFailure.offline;
      } on Object {
        failure = TafsirFailure.offline;
      }
      if (attempt + 1 < maxAttempts) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    throw TafsirException(failure);
  }

  /// Turns the API's HTML into plain, readable paragraphs.
  ///
  /// Block-level tags become paragraph breaks, inline tags are dropped, HTML
  /// entities are decoded and runs of whitespace are collapsed. Arabic and
  /// Urdu text are left untouched.
  static String stripHtml(String html) {
    if (html.trim().isEmpty) return '';
    final withBreaks = html.replaceAll(
      RegExp(r'<\s*(br|/p|/h[1-6]|/li|/div|/blockquote|/tr)\s*/?>',
          caseSensitive: false),
      '\n\n',
    );
    final withoutTags = withBreaks.replaceAll(RegExp(r'<[^>]*>'), ' ');
    final decoded = _decodeEntities(withoutTags);
    final paragraphs = decoded
        .split(RegExp(r'\n+'))
        .map((paragraph) => paragraph.replaceAll(RegExp(r'[ \t\r\f]+'), ' ').trim())
        .where((paragraph) => paragraph.isNotEmpty)
        .toList(growable: false);
    return paragraphs.join('\n\n');
  }

  static const Map<String, String> _namedEntities = <String, String>{
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': ' ',
    'ldquo': '“',
    'rdquo': '”',
    'lsquo': '‘',
    'rsquo': '’',
    'mdash': '—',
    'ndash': '–',
    'hellip': '…',
  };

  static String _decodeEntities(String input) {
    return input.replaceAllMapped(
      RegExp(r'&(#[xX]?[0-9a-fA-F]+|[a-zA-Z]+);'),
      (match) {
        final entity = match.group(1)!;
        if (entity.startsWith('#x') || entity.startsWith('#X')) {
          final code = int.tryParse(entity.substring(2), radix: 16);
          return code == null ? match.group(0)! : String.fromCharCode(code);
        }
        if (entity.startsWith('#')) {
          final code = int.tryParse(entity.substring(1));
          return code == null ? match.group(0)! : String.fromCharCode(code);
        }
        return _namedEntities[entity.toLowerCase()] ?? match.group(0)!;
      },
    );
  }
}
