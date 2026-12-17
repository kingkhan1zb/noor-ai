/// Islamic baby names model and loader.
///
/// The names come from a CC0 Muslim names dataset recorded in
/// `assets/seed/islamic_baby_names.json` (source and licence are shown in the
/// UI). Meanings are imported, never generated, and still need human review.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// One name with its Arabic script, meaning and gender.
class BabyName {
  const BabyName({
    required this.name,
    this.arabic = '',
    this.meaning = '',
    this.gender = '',
  });

  final String name;
  final String arabic;
  final String meaning;

  /// `male`, `female` or empty when the source does not say.
  final String gender;

  bool get isMale => gender == 'male';
  bool get isFemale => gender == 'female';

  /// Case-insensitive match over the name, Arabic and meaning.
  bool matches(String query) {
    if (query.isEmpty) return true;
    return name.toLowerCase().contains(query) ||
        arabic.contains(query) ||
        meaning.toLowerCase().contains(query);
  }

  static BabyName? fromJson(Object? value) {
    if (value is! Map) return null;
    final name = (value['name'] as String? ?? '').trim();
    if (name.isEmpty) return null;
    return BabyName(
      name: name,
      arabic: (value['arabic'] as String? ?? '').trim(),
      meaning: (value['meaning'] as String? ?? '').trim(),
      gender: (value['gender'] as String? ?? '').trim().toLowerCase(),
    );
  }
}

/// The parsed asset with its provenance.
class BabyNamesContent {
  const BabyNamesContent({
    this.names = const <BabyName>[],
    this.source = '',
    this.license = '',
    this.note = '',
    this.curated = false,
  });

  final List<BabyName> names;
  final String source;
  final String license;
  final String note;
  final bool curated;

  bool get isEmpty => names.isEmpty;
}

/// Filters by query, gender (`all`, `male`, `female`) and favourites.
List<BabyName> filterBabyNames(
  List<BabyName> names, {
  String query = '',
  String gender = 'all',
  bool favouritesOnly = false,
  Set<String> favourites = const <String>{},
}) {
  final trimmed = query.trim().toLowerCase();
  return <BabyName>[
    for (final name in names)
      if ((gender == 'all' || name.gender == gender) &&
          (!favouritesOnly || favourites.contains(name.name)) &&
          name.matches(trimmed))
        name,
  ];
}

/// Parses the asset; invalid entries are dropped.
BabyNamesContent parseBabyNames(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const BabyNamesContent();
  }
  if (decoded is! Map<String, dynamic>) return const BabyNamesContent();
  final entries = decoded['entries'];
  final names = <BabyName>[
    if (entries is List)
      for (final item in entries) ?BabyName.fromJson(item),
  ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return BabyNamesContent(
    names: names,
    source: decoded['source'] as String? ?? '',
    license: decoded['license'] as String? ?? '',
    note: decoded['note'] as String? ?? '',
    curated: decoded['curated'] as bool? ?? false,
  );
}

/// Loads the bundled names once.
class BabyNamesLibrary {
  BabyNamesLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/islamic_baby_names.json';

  final AssetBundle _assetBundle;
  BabyNamesContent? _content;

  Future<BabyNamesContent> load() async {
    final cached = _content;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final content = parseBabyNames(utf8.decode(Uint8List.sublistView(data)));
    _content = content;
    return content;
  }
}
