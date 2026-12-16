import 'package:flutter/widgets.dart';

import 'noor_l10n.dart';

/// Learning-tab strings (English and Urdu), keyed with the `learning.` prefix.
///
/// Kept beside [NoorStrings] rather than inside `noor_l10n.dart` so the core
/// localization table stays untouched.
const Map<String, String> learningStringsEn = <String, String>{
  'learning.title': 'Arabic Lab',
  'learning.subtitle': 'Grammar lessons and a word explorer, built from the Qur’an.',
  'learning.lessons': 'Lessons',
  'learning.lessonsSubtitle': 'A gentle start with Qur’anic grammar',
  'learning.wordExplorer': 'Word explorer',
  'learning.wordExplorerSubtitle': 'The most frequent words and where they appear',
  'learning.searchHint': 'Search lessons',
  'learning.searchWordsHint': 'Search a word or meaning',
  'learning.all': 'All',
  'learning.remaining': 'Not completed',
  'learning.completed': 'Completed',
  'learning.notStarted': 'Not started',
  'learning.done': 'Done',
  'learning.progress': 'Progress',
  'learning.completedCount': '{done} of {total} lessons completed',
  'learning.markComplete': 'Mark lesson complete',
  'learning.markIncomplete': 'Mark as not completed',
  'learning.completedSnack': 'Lesson completed. Well done!',
  'learning.examples': 'Examples',
  'learning.lesson': 'Lesson',
  'learning.exampleCount': '{count} examples',
  'learning.noResults': 'No lessons match your search.',
  'learning.noWords': 'No words match your search.',
  'learning.occurrences': '{count} occurrences',
  'learning.verseCount': '{count} verses',
  'learning.verses': 'Verses with this word',
  'learning.openInReader': 'Open in reader',
  'learning.loading': 'Loading…',
  'learning.failed': 'Could not load this content.',
  'learning.topWords': 'Top {count} words',
};

const Map<String, String> learningStringsUr = <String, String>{
  'learning.title': 'عربی لیب',
  'learning.subtitle': 'قرآن کے الفاظ سے گرامر کے اسباق اور لفظوں کی تلاش۔',
  'learning.lessons': 'اسباق',
  'learning.lessonsSubtitle': 'قرآنی عربی گرامر کی آسان شروعات',
  'learning.wordExplorer': 'لفظوں کی تلاش',
  'learning.wordExplorerSubtitle': 'سب سے زیادہ آنے والے الفاظ اور ان کے مقامات',
  'learning.searchHint': 'اسباق تلاش کریں',
  'learning.searchWordsHint': 'لفظ یا معنی تلاش کریں',
  'learning.all': 'سب',
  'learning.remaining': 'باقی',
  'learning.completed': 'مکمل',
  'learning.notStarted': 'شروع نہیں ہوا',
  'learning.done': 'مکمل',
  'learning.progress': 'پیش رفت',
  'learning.completedCount': '{done} از {total} اسباق مکمل',
  'learning.markComplete': 'سبق مکمل کریں',
  'learning.markIncomplete': 'مکمل نہ ہونے کی علامت لگائیں',
  'learning.completedSnack': 'سبق مکمل ہو گیا۔ بہت خوب!',
  'learning.examples': 'مثالیں',
  'learning.lesson': 'سبق',
  'learning.exampleCount': '{count} مثالیں',
  'learning.noResults': 'آپ کی تلاش سے کوئی سبق نہیں ملا۔',
  'learning.noWords': 'آپ کی تلاش سے کوئی لفظ نہیں ملا۔',
  'learning.occurrences': '{count} بار آیا',
  'learning.verseCount': '{count} آیات',
  'learning.verses': 'اس لفظ والی آیات',
  'learning.openInReader': 'قاری میں کھولیں',
  'learning.loading': 'لوڈ ہو رہا ہے…',
  'learning.failed': 'یہ مواد لوڈ نہیں ہو سکا۔',
  'learning.topWords': 'سب سے زیادہ آنے والے {count} الفاظ',
};

/// Looks up a learning string in the active language, falling back to English.
String learningString(String key, {bool urdu = false, Map<String, String>? values}) {
  final table = urdu ? learningStringsUr : learningStringsEn;
  var text = table[key] ?? learningStringsEn[key] ?? key;
  if (values != null) {
    for (final entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
  }
  return text;
}

extension LearningL10nX on BuildContext {
  /// Whether the interface is currently in Urdu (and therefore RTL).
  bool get isUrduUi => NoorLocalizations.of(this).isUrdu;

  /// Localized learning string with optional `{placeholder}` values.
  String learning(String key, [Map<String, String>? values]) {
    var text = NoorLocalizations.of(this).t(key);
    if (values != null) {
      for (final entry in values.entries) {
        text = text.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return text;
  }
}
