import 'package:flutter/widgets.dart';

import 'noor_l10n.dart';

/// Page-mode UI strings (mushaf page browsing, Juz/Hizb navigation and the
/// sajda verse list).
///
/// Kept beside [NoorStrings] so this feature can grow without touching the
/// shared table. Every key uses the `page.` prefix; Qur'an text and surah names
/// are content and never routed through here.
///
/// Values may contain `{name}` placeholders filled by [pageModeString].
const Map<String, String> pageModeStringsEn = <String, String>{
  'page.mushafMode': 'Mushaf page mode',
  'page.sajdaVerses': 'Sajda verses',
  'page.page': 'Page',
  'page.pageLine': 'Page {page}',
  'page.pageOf': 'Page {page} of {total}',
  'page.juz': 'Juz',
  'page.juzLine': 'Juz {juz}',
  'page.hizb': 'Hizb',
  'page.hizbLine': 'Hizb {hizb} · Quarter {quarter}',
  'page.navigation': 'Navigation',
  'page.juzNavigation': 'Juz',
  'page.hizbNavigation': 'Hizb quarters',
  'page.rukuUnavailable': 'Ruku markings are not part of the bundled dataset.',
  'page.jumpToPage': 'Jump to page',
  'page.pageNumberHint': 'Page number (1–604)',
  'page.invalidPage': 'Enter a page between 1 and {total}.',
  'page.go': 'Go',
  'page.previousPage': 'Previous page',
  'page.nextPage': 'Next page',
  'page.verseActions': 'Verse actions',
  'page.bookmark': 'Bookmark',
  'page.removeBookmark': 'Remove bookmark',
  'page.playAudio': 'Play recitation',
  'page.openInReader': 'Open in reader',
  'page.sajdaVerse': 'Sajda verse',
  'page.aboutTitle': 'About this page view',
  'page.aboutBody':
      'Pages follow Madani mushaf numbering (1–604). The bundled dataset has no exact 15-line page layout, so lines are approximated with justified text.',
  'page.loading': 'Preparing the mushaf…',
  'page.emptyPage': 'This page has no verses in the bundled text.',
  'page.error': 'The Qur’an text could not be loaded.',
  'page.sajdaSubtitle': 'All 15 places of prostration, in order.',
  'page.sajdaCount': '{count} verses',
  'page.noSajda': 'No sajda verses found in the bundled text.',
};

const Map<String, String> pageModeStringsUr = <String, String>{
  'page.mushafMode': 'مصحف صفحہ موڈ',
  'page.sajdaVerses': 'سجدہ کی آیات',
  'page.page': 'صفحہ',
  'page.pageLine': 'صفحہ {page}',
  'page.pageOf': 'صفحہ {page} از {total}',
  'page.juz': 'پارہ',
  'page.juzLine': 'پارہ {juz}',
  'page.hizb': 'حزب',
  'page.hizbLine': 'حزب {hizb} · ربع {quarter}',
  'page.navigation': 'نیویگیشن',
  'page.juzNavigation': 'پارے',
  'page.hizbNavigation': 'حزب کے ربع',
  'page.rukuUnavailable': 'رکوع کے نشانات شامل ڈیٹا میں موجود نہیں ہیں۔',
  'page.jumpToPage': 'صفحے پر جائیں',
  'page.pageNumberHint': 'صفحہ نمبر (1–604)',
  'page.invalidPage': '1 سے {total} کے درمیان صفحہ نمبر درج کریں۔',
  'page.go': 'جائیں',
  'page.previousPage': 'پچھلا صفحہ',
  'page.nextPage': 'اگلا صفحہ',
  'page.verseActions': 'آیت کے اختیارات',
  'page.bookmark': 'بک مارک کریں',
  'page.removeBookmark': 'بک مارک ہٹائیں',
  'page.playAudio': 'تلاوت چلائیں',
  'page.openInReader': 'ریڈر میں کھولیں',
  'page.sajdaVerse': 'سجدہ کی آیت',
  'page.aboutTitle': 'اس صفحہ موڈ کے بارے میں',
  'page.aboutBody':
      'صفحات مدنی مصحف کی ترتیب (1–604) کے مطابق ہیں۔ شامل ڈیٹا میں 15 سطروں والی اصل مصحف ترتیب موجود نہیں، اس لیے سطریں جواز شدہ متن کے ساتھ اندازاً دکھائی گئی ہیں۔',
  'page.loading': 'مصحف تیار ہو رہا ہے…',
  'page.emptyPage': 'اس صفحے پر شامل متن میں کوئی آیت نہیں۔',
  'page.error': 'قرآن کا متن لوڈ نہیں ہو سکا۔',
  'page.sajdaSubtitle': 'سجدے کے پندرہ مقامات، ترتیب کے ساتھ۔',
  'page.sajdaCount': '{count} آیات',
  'page.noSajda': 'شامل متن میں سجدہ کی کوئی آیت نہیں ملی۔',
};

/// Resolves a page-mode string for the active language.
///
/// Shared keys already present in [NoorStrings] win; otherwise the page-mode
/// tables are consulted, falling back to English. `{name}` placeholders in
/// [values] are filled in afterwards.
String pageModeString(
  BuildContext context,
  String key, [
  Map<String, Object>? values,
]) {
  final strings = context.strings;
  var text = strings.t(key);
  if (values != null) {
    for (final entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
  }
  return text;
}

extension PageModeL10nX on BuildContext {
  /// Shorthand for [pageModeString] on this context.
  String pageMode(String key, [Map<String, Object>? values]) =>
      pageModeString(this, key, values);
}
