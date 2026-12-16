/// Asma-ul-Husna model and loader.
///
/// The names of Allah are religious content and are never generated here. The
/// bundled asset starts empty; reviewed entries are added later with their
/// meaning and an optional human-recorded audio path. This library mirrors the
/// other seed readers (tolerant parsing, one cached load).
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// One reviewed name.
class AsmaName {
  const AsmaName({
    required this.number,
    required this.arabic,
    this.transliteration = '',
    this.meaningEn = '',
    this.meaningUr = '',
    this.audioPath,
  });

  /// 1..99.
  final int number;
  final String arabic;
  final String transliteration;
  final String meaningEn;
  final String meaningUr;

  /// Path inside the `worship-audio` Supabase bucket, or null.
  final String? audioPath;

  String meaning(bool urdu) => urdu && meaningUr.isNotEmpty ? meaningUr : meaningEn;

  bool get hasAudio => audioPath != null && audioPath!.trim().isNotEmpty;

  static AsmaName? fromJson(Object? value) {
    if (value is! Map) return null;
    final number = value['number'] is num ? (value['number'] as num).toInt() : null;
    final arabic = (value['arabic'] as String? ?? '').trim();
    if (number == null || number < 1 || number > 99 || arabic.isEmpty) return null;
    final audio = value['audioPath'] as String?;
    return AsmaName(
      number: number,
      arabic: arabic,
      transliteration: value['transliteration'] as String? ?? '',
      meaningEn: value['meaning'] is Map ? (value['meaning']['en'] as String? ?? '') : '',
      meaningUr: value['meaning'] is Map ? (value['meaning']['ur'] as String? ?? '') : '',
      audioPath: audio == null || audio.trim().isEmpty ? null : audio,
    );
  }
}

/// Parses the asset into a sorted list; invalid entries are dropped.
List<AsmaName> parseAsma(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const <AsmaName>[];
  }
  if (decoded is! Map<String, dynamic>) return const <AsmaName>[];
  final entries = decoded['entries'];
  if (entries is! List) return const <AsmaName>[];
  final names = <AsmaName>[
    for (final item in entries) ?AsmaName.fromJson(item),
  ]..sort((a, b) => a.number.compareTo(b.number));
  return names;
}

/// Loads the bundled asset once.
class AsmaLibrary {
  AsmaLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/asma_ul_husna.json';
  static const String audioBucket = 'worship-audio';

  final AssetBundle _assetBundle;
  List<AsmaName>? _names;

  Future<List<AsmaName>> load() async {
    final cached = _names;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final names = parseAsma(utf8.decode(Uint8List.sublistView(data)));
    _names = names;
    return names;
  }
}
