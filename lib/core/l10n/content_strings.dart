import 'package:flutter/widgets.dart';

import 'noor_l10n.dart';

/// UI strings for the content libraries (Duas and Hadith).
///
/// Keys use the `content.` prefix and live here because `noor_l10n.dart` is
/// owned elsewhere. Read them through [ContentStringsX].
const Map<String, String> contentStringsEn = <String, String>{
  // Duas library.
  'content.duas.favourites': 'Favourites',
  'content.duas.favourite': 'Save dua',
  'content.duas.unfavourite': 'Remove from saved',
  'content.duas.noFavourites': 'No saved duas yet. Tap the heart on a dua to save it.',
  'content.duas.saved': 'Saved',
  'content.duas.removed': 'Removed from saved',

  // Hadith library.
  'content.hadith.expandedNote':
      'Also includes Nawawi’s Forty, Sunan Abu Dawud and Jami’ at-Tirmidhi from the same open Hadith API.',
};

const Map<String, String> contentStringsUr = <String, String>{
  // Duas library.
  'content.duas.favourites': 'پسندیدہ',
  'content.duas.favourite': 'دعا محفوظ کریں',
  'content.duas.unfavourite': 'محفوظ سے ہٹائیں',
  'content.duas.noFavourites': 'ابھی کوئی دعا محفوظ نہیں۔ محفوظ کرنے کے لیے دعا پر دل کا نشان دبائیں۔',
  'content.duas.saved': 'محفوظ ہو گئی',
  'content.duas.removed': 'محفوظ سے ہٹا دی گئی',

  // Hadith library.
  'content.hadith.expandedNote':
      'اسی اوپن حدیث API سے نووی کی چالیس احادیث، سنن ابو داؤد اور جامع ترمذی بھی شامل ہیں۔',
};

/// Resolves a `content.` string for the active language and fills `{name}`
/// placeholders from [params].
extension ContentStringsX on BuildContext {
  String content(
    String key, [
    Map<String, String> params = const <String, String>{},
  ]) {
    final strings = this.strings;
    var text = strings.t(key);
    for (final entry in params.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
    return text;
  }
}
