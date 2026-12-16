import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Decodes `quran_indopak.json` into reference → IndoPak text.
/// Top-level so it can run in an isolate.
Map<String, String> _decodeIndoPak(Uint8List bytes) {
  final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return <String, String>{
    for (final entry in decoded.entries) entry.key: entry.value?.toString() ?? '',
  };
}

/// Parses off the main isolate where isolates are available.
///
/// Web has no isolates, so it parses inline. Debug builds (including widget
/// tests) also stay inline: the test binding's fake clock never delivers the
/// isolate's completion message.
Future<Map<String, String>> _decodeIndoPakAsync(Uint8List bytes) {
  if (kIsWeb || kDebugMode) {
    return Future<Map<String, String>>.value(_decodeIndoPak(bytes));
  }
  return compute(_decodeIndoPak, bytes);
}

/// Lazily loads the bundled IndoPak script text, once per instance.
///
/// The Uthmani dataset stays the verified default; this is an optional display
/// script for readers used to the South Asian mushaf convention.
///
/// Provenance: Digital Khatt IndoPak script text (QUL / Tarteel, MIT), paired
/// with the DigitalKhatt IndoPak face (SIL OFL 1.1). Ayah-end markers and
/// numbers are stripped because the reader draws its own medallion.
class IndoPakSource {
  IndoPakSource({AssetBundle? assetBundle}) : _bundle = assetBundle ?? rootBundle;

  static const String assetPath = 'assets/quran/quran_indopak.json';

  final AssetBundle _bundle;
  Map<String, String>? _data;
  Future<void>? _loading;

  bool get loaded => _data != null;

  /// Loads the asset on first use; later calls are no-ops.
  Future<void> load() {
    if (_data != null) return Future<void>.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _bundle.load(assetPath);
      _data = await _decodeIndoPakAsync(Uint8List.sublistView(raw));
    } finally {
      _loading = null;
    }
  }

  /// IndoPak text for [surah]:[ayah], or null when the asset is not loaded
  /// yet or the verse is missing (the reader then keeps the Uthmani text).
  String? textFor(int surah, int ayah) => _data?['$surah:$ayah'];
}
