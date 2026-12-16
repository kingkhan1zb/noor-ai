import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/models/quran_models.dart';
import '../../domain/repositories/quran_repository.dart';

/// Raw asset bytes, bundled so one isolate decodes and parses the whole
/// startup payload.
class _QuranAssetBytes {
  const _QuranAssetBytes({required this.dataset, required this.tajweed, required this.seed});

  final Uint8List dataset;
  final Uint8List tajweed;
  final Uint8List seed;
}

/// Everything [QuranAssetRepository.load] needs, decoded off the main isolate.
class _ParsedQuranAssets {
  const _ParsedQuranAssets({
    required this.source,
    required this.surahs,
    required this.verses,
    required this.samples,
    required this.rules,
  });

  final Map<String, String> source;
  final List<SurahMeta> surahs;
  final List<Verse> verses;
  final List<TajweedSample> samples;
  final List<TajweedRule> rules;
}

/// Decodes UTF-8 and parses the Qur'an dataset, tajweed samples and tajweed
/// rules. Top-level so it can run in an isolate.
_ParsedQuranAssets _parseQuranAssets(_QuranAssetBytes bytes) {
  final dataset = jsonDecode(utf8.decode(bytes.dataset)) as Map<String, dynamic>;
  final source = (dataset['source'] as Map<String, dynamic>? ?? const <String, dynamic>{})
      .map((key, value) => MapEntry(key, value.toString()));
  final surahs = (dataset['surahs'] as List<dynamic>)
      .map((item) => SurahMeta.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);
  final verses = (dataset['verses'] as List<dynamic>)
      .map((item) => Verse.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);

  final tajweed = jsonDecode(utf8.decode(bytes.tajweed)) as Map<String, dynamic>;
  final samples = (tajweed['samples'] as List<dynamic>)
      .map((item) => TajweedSample.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);

  final seed = jsonDecode(utf8.decode(bytes.seed)) as Map<String, dynamic>;
  final rules = (seed['rules'] as List<dynamic>)
      .map((item) => TajweedRule.fromJson(item as Map<String, dynamic>))
      .toList(growable: false);

  return _ParsedQuranAssets(
    source: source,
    surahs: surahs,
    verses: verses,
    samples: samples,
    rules: rules,
  );
}

/// Parses off the main isolate where isolates are available.
///
/// Web has no isolates, so it parses inline. Debug builds (including widget
/// tests) also stay inline: the test binding's fake clock never delivers the
/// isolate's completion message.
Future<_ParsedQuranAssets> _parseQuranAssetsAsync(_QuranAssetBytes bytes) {
  if (kIsWeb || kDebugMode) {
    return Future<_ParsedQuranAssets>.value(_parseQuranAssets(bytes));
  }
  return compute(_parseQuranAssets, bytes);
}

class QuranAssetRepository implements QuranRepository {
  QuranAssetRepository({AssetBundle? assetBundle})
      : assetBundle = assetBundle ?? rootBundle;

  final AssetBundle assetBundle;

  List<SurahMeta> _surahs = <SurahMeta>[];
  final Map<int, List<Verse>> _versesBySurah = <int, List<Verse>>{};
  final Map<int, Verse> _versesByGlobal = <int, Verse>{};
  List<TajweedRule> _rules = <TajweedRule>[];
  final Map<String, TajweedSample> _samples = <String, TajweedSample>{};
  Map<String, String> _source = <String, String>{};

  @override
  List<SurahMeta> get surahs => List.unmodifiable(_surahs);

  @override
  List<TajweedRule> get tajweedRules => List.unmodifiable(_rules);

  @override
  List<TajweedSample> get tajweedSamples => List.unmodifiable(_samples.values);

  @override
  Map<String, String> get sourceAttribution => Map.unmodifiable(_source);

  @override
  Future<void> load() async {
    if (_surahs.isNotEmpty) return;
    final bytes = await Future.wait(<Future<Uint8List>>[
      _loadBytes('assets/quran/quran_dataset.json'),
      _loadBytes('assets/quran/tajweed_samples.json'),
      _loadBytes('assets/seed/tajweed_seed.json'),
    ]);
    final parsed = await _parseQuranAssetsAsync(
      _QuranAssetBytes(dataset: bytes[0], tajweed: bytes[1], seed: bytes[2]),
    );

    _source = parsed.source;
    _surahs = parsed.surahs;
    for (final verse in parsed.verses) {
      (_versesBySurah[verse.surahNumber] ??= <Verse>[]).add(verse);
      _versesByGlobal[verse.globalNumber] = verse;
    }
    for (final entry in _versesBySurah.entries) {
      entry.value.sort((a, b) => a.numberInSurah.compareTo(b.numberInSurah));
    }
    for (final sample in parsed.samples) {
      _samples[sample.ref] = sample;
    }
    _rules = parsed.rules;
  }

  /// Loads asset bytes directly. Decoding and parsing happen in
  /// [_parseQuranAssets], which runs off the main isolate in release builds.
  Future<Uint8List> _loadBytes(String key) async {
    final data = await assetBundle.load(key);
    return Uint8List.sublistView(data);
  }

  @override
  List<Verse> versesForSurah(int surahNumber) =>
      List.unmodifiable(_versesBySurah[surahNumber] ?? const <Verse>[]);

  @override
  Verse? verseByGlobalNumber(int globalNumber) => _versesByGlobal[globalNumber];

  @override
  Verse? firstVerseOfSurah(int surahNumber) {
    final verses = _versesBySurah[surahNumber];
    return verses == null || verses.isEmpty ? null : verses.first;
  }

  @override
  TajweedSample? tajweedSample(String ref) => _samples[ref];
}
