/// Wudu and Namaz guide model and loader.
///
/// The bundled JSON is an outline: step names plus Qur'anic references. Step
/// details stay empty until a qualified reviewer supplies them, because the
/// schools differ on what is obligatory, sunnah and how often an act repeats.
/// This library never composes religious rulings.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import 'prayer_school.dart';

/// One `surah:ayah` pointer into the Qur'an reader.
class GuideRef {
  const GuideRef({required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  String get label => '$surah:$ayah';

  static GuideRef? fromJson(Object? value) {
    if (value is! Map) return null;
    final surah = (value['surah'] as num?)?.toInt();
    final ayah = (value['ayah'] as num?)?.toInt();
    if (surah == null || ayah == null) return null;
    if (surah < 1 || surah > 114 || ayah < 1) return null;
    return GuideRef(surah: surah, ayah: ayah);
  }
}

/// A school-specific detail for one step.
///
/// Only present in the asset when a reviewer has written it for that school;
/// otherwise the step's shared detail (usually empty) is shown.
class GuideStepVariant {
  const GuideStepVariant({
    this.detailEn = '',
    this.detailUr = '',
    this.status = 'pending_review',
  });

  final String detailEn;
  final String detailUr;
  final String status;

  bool get hasDetail => detailEn.trim().isNotEmpty || detailUr.trim().isNotEmpty;

  String detail(bool urdu) => urdu && detailUr.isNotEmpty ? detailUr : detailEn;

  factory GuideStepVariant.fromJson(Map<String, dynamic> json) {
    final detail = json['detail'];
    return GuideStepVariant(
      detailEn: detail is Map ? detail['en'] as String? ?? '' : json['detail'] as String? ?? '',
      detailUr: detail is Map ? detail['ur'] as String? ?? '' : '',
      status: json['status'] as String? ?? 'pending_review',
    );
  }
}

/// One step of the guide. [status] is `pending_review` until a human has
/// written and checked [detail].
class GuideStep {
  const GuideStep({
    required this.id,
    required this.titleEn,
    required this.titleUr,
    required this.detailEn,
    required this.detailUr,
    required this.status,
    this.variants = const <String, GuideStepVariant>{},
  });

  final String id;
  final String titleEn;
  final String titleUr;
  final String detailEn;
  final String detailUr;
  final String status;

  /// School name (`hanafi`, `shafi`, `maliki`, `hanbali`) to its variant.
  final Map<String, GuideStepVariant> variants;

  bool get hasDetail => detailEn.trim().isNotEmpty || detailUr.trim().isNotEmpty;

  /// The variant for [school], if a reviewer has supplied one.
  GuideStepVariant? variantFor(PrayerSchool school) => variants[school.name];

  /// True when this step has a detail for [school], specific or shared.
  bool hasDetailFor(PrayerSchool school) {
    final variant = variantFor(school);
    return (variant != null && variant.hasDetail) || hasDetail;
  }

  /// School-specific detail when it exists, otherwise the shared detail.
  String detailFor(PrayerSchool school, bool urdu) {
    final variant = variantFor(school);
    if (variant != null && variant.hasDetail) return variant.detail(urdu);
    return detail(urdu);
  }

  String title(bool urdu) => urdu && titleUr.isNotEmpty ? titleUr : titleEn;

  String detail(bool urdu) => urdu && detailUr.isNotEmpty ? detailUr : detailEn;

  factory GuideStep.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final detail = json['detail'];
    final variants = json['variants'];
    return GuideStep(
      id: json['id'] as String? ?? '',
      titleEn: title is Map ? title['en'] as String? ?? '' : '',
      titleUr: title is Map ? title['ur'] as String? ?? '' : '',
      detailEn: detail is Map ? detail['en'] as String? ?? '' : '',
      detailUr: detail is Map ? detail['ur'] as String? ?? '' : '',
      status: json['status'] as String? ?? 'pending_review',
      variants: <String, GuideStepVariant>{
        if (variants is Map)
          for (final entry in variants.entries)
            if (entry.key is String && entry.value is Map<String, dynamic>)
              entry.key as String: GuideStepVariant.fromJson(entry.value as Map<String, dynamic>),
      },
    );
  }
}

/// One section: Wudu or Namaz.
class GuideSection {
  const GuideSection({this.refs = const <GuideRef>[], this.steps = const <GuideStep>[]});

  final List<GuideRef> refs;
  final List<GuideStep> steps;

  factory GuideSection.fromJson(Map<String, dynamic>? json) => GuideSection(
        refs: <GuideRef>[
          for (final item in (json?['refs'] as List<dynamic>? ?? const <dynamic>[]))
            ?GuideRef.fromJson(item),
        ],
        steps: <GuideStep>[
          for (final item in (json?['steps'] as List<dynamic>? ?? const <dynamic>[]))
            if (item is Map<String, dynamic>) GuideStep.fromJson(item),
        ],
      );
}

/// The whole parsed asset.
class WuduNamazGuide {
  const WuduNamazGuide({
    this.wudu = const GuideSection(),
    this.namaz = const GuideSection(),
    this.note = '',
    this.curated = false,
  });

  final GuideSection wudu;
  final GuideSection namaz;
  final String note;
  final bool curated;
}

/// Parses the asset; malformed input yields an empty guide.
WuduNamazGuide parseWuduNamazGuide(String jsonText) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    return const WuduNamazGuide();
  }
  if (decoded is! Map<String, dynamic>) return const WuduNamazGuide();
  return WuduNamazGuide(
    wudu: GuideSection.fromJson(decoded['wudu'] as Map<String, dynamic>?),
    namaz: GuideSection.fromJson(decoded['namaz'] as Map<String, dynamic>?),
    note: decoded['note'] as String? ?? '',
    curated: decoded['curated'] as bool? ?? false,
  );
}

/// Loads the bundled guide once.
class WuduGuideLibrary {
  WuduGuideLibrary({AssetBundle? assetBundle}) : _assetBundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/seed/wudu_namaz_guide.json';

  final AssetBundle _assetBundle;
  WuduNamazGuide? _guide;

  Future<WuduNamazGuide> load() async {
    final cached = _guide;
    if (cached != null) return cached;
    final data = await _assetBundle.load(assetPath);
    final guide = parseWuduNamazGuide(utf8.decode(Uint8List.sublistView(data)));
    _guide = guide;
    return guide;
  }
}
