/// The bundled Duas library.
///
/// Duas are loaded from `assets/seed/duas.json`. Qur'anic Arabic text is taken
/// verbatim from the bundled verified Qur'an dataset; the app never composes
/// Arabic text itself. Translations are human-written renderings.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// Category ids used by the filter chips.
class DuaCategory {
  const DuaCategory._();

  static const String quran = 'quran';
  static const String daily = 'daily';
  static const String remembrance = 'remembrance';
  static const String comfort = 'comfort';
}

/// One dua with its Arabic text, transliteration, translations and source.
class Dua {
  const Dua({
    required this.id,
    required this.category,
    required this.titleEn,
    required this.titleUr,
    required this.arabic,
    required this.transliteration,
    required this.translationEn,
    required this.translationUr,
    required this.source,
  });

  final String id;
  final String category;
  final String titleEn;
  final String titleUr;
  final String arabic;
  final String transliteration;
  final String translationEn;
  final String translationUr;
  final String source;

  bool get fromQuran => category == DuaCategory.quran;

  String title({required bool urdu}) => urdu ? titleUr : titleEn;

  String translation({required bool urdu}) => urdu ? translationUr : translationEn;

  /// Lower-cased haystack used by the search field.
  String get searchText => <String>[
        titleEn,
        titleUr,
        transliteration,
        translationEn,
        translationUr,
        source,
      ].join(' ').toLowerCase();

  bool matches(String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    return searchText.contains(trimmed);
  }

  /// The text copied by the detail view: Arabic, transliteration, meaning and
  /// source, so a pasted dua stays attributable.
  String copyText({required bool urdu}) =>
      '$arabic\n\n$transliteration\n\n${translation(urdu: urdu)}\n\n$source';

  factory Dua.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final translation = json['translation'];
    return Dua(
      id: json['id'] as String,
      category: json['category'] as String? ?? DuaCategory.daily,
      titleEn: _localized(title, 'en'),
      titleUr: _localized(title, 'ur'),
      arabic: json['arabic'] as String? ?? '',
      transliteration: json['transliteration'] as String? ?? '',
      translationEn: _localized(translation, 'en'),
      translationUr: _localized(translation, 'ur'),
      source: json['source'] as String? ?? '',
    );
  }

  static String _localized(Object? value, String language) {
    if (value is String) return value;
    if (value is Map) {
      final text = value[language];
      if (text != null) return text.toString();
      return value.values.isEmpty ? '' : value.values.first.toString();
    }
    return '';
  }
}

/// Parses the compiled duas asset. Kept separate from asset loading so it can
/// be unit tested with a literal JSON string.
List<Dua> parseDuas(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const <Dua>[];
  }
  if (decoded is! Map<String, dynamic>) return const <Dua>[];
  final items = decoded['duas'];
  if (items is! List) return const <Dua>[];
  return <Dua>[
    for (final item in items)
      if (item is Map<String, dynamic>) Dua.fromJson(item),
  ];
}

/// Loads the bundled duas once.
class DuaLibrary {
  DuaLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/duas.json';

  final AssetBundle _assetBundle;
  List<Dua>? _duas;

  Future<List<Dua>> load() async {
    final cached = _duas;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final parsed = parseDuas(utf8.decode(Uint8List.sublistView(data)));
    _duas = parsed;
    return parsed;
  }
}
