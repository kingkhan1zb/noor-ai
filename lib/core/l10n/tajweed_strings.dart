import 'package:flutter/widgets.dart';

import 'noor_l10n.dart';

/// English UI strings for the Tajweed screens.
///
/// Keys are namespaced with `tajweed.` so they can be merged into the shared
/// [NoorStrings] tables without colliding with other screens.
const Map<String, String> tajweedStringsEn = <String, String>{
  'tajweed.title': 'Tajweed',
  'tajweed.myRecitations': 'My recitations',
  'tajweed.readWithTajweed': 'Read with Tajweed',
  'tajweed.readWithTajweedSubtitle': 'Colour-coded annotations from a verified Quran edition.',
  'tajweed.colourLegendSample': 'Colour legend · sample {ref}',
  'tajweed.verified': 'Verified',
  'tajweed.ruleByRuleLessons': 'Rule-by-rule lessons',
  'tajweed.ruleByRuleLessonsSubtitle': 'Colour is always paired with the rule name.',
  'tajweed.notStarted': 'Not started',
  'tajweed.answersCount': '{count} answers',
  'tajweed.lessonComplete': 'Lesson complete. Your answers were saved.',
  'tajweed.noQuizProgress': 'No quiz progress yet',
  'tajweed.percentCorrect': '{percent} percent correct',
  'tajweed.progressNotStarted': 'Progress: not started',
  'tajweed.progressCorrect': 'Progress: {correct}/{attempts} correct',
  'tajweed.colourCodedSample': 'Colour-coded sample · {ref}',
  'tajweed.markedWith':
      'Marked with: {code} · {title}. Colours follow the verified Tajweed edition.',
  'tajweed.practiceQuiz': 'Practice quiz',
  'tajweed.correct': 'Correct. {explanation}',
  'tajweed.notQuite': 'Not quite. {explanation}',
  'tajweed.nextQuestion': 'Next question',
  'tajweed.generating': 'Generating…',
  'tajweed.generateQuiz': 'Generate extra quiz with AI',
};

/// Urdu UI strings for the Tajweed screens.
const Map<String, String> tajweedStringsUr = <String, String>{
  'tajweed.title': 'تجوید',
  'tajweed.myRecitations': 'میری تلاوتیں',
  'tajweed.readWithTajweed': 'تجوید کے ساتھ پڑھیں',
  'tajweed.readWithTajweedSubtitle': 'تصدیق شدہ قرآن ایڈیشن سے رنگوں کے ساتھ نشان زدہ قواعد۔',
  'tajweed.colourLegendSample': 'رنگوں کی کلید · نمونہ {ref}',
  'tajweed.verified': 'تصدیق شدہ',
  'tajweed.ruleByRuleLessons': 'قاعدہ بہ قاعدہ اسباق',
  'tajweed.ruleByRuleLessonsSubtitle': 'رنگ ہمیشہ قاعدے کے نام کے ساتھ آتا ہے۔',
  'tajweed.notStarted': 'شروع نہیں ہوا',
  'tajweed.answersCount': '{count} جوابات',
  'tajweed.lessonComplete': 'سبق مکمل ہو گیا۔ آپ کے جوابات محفوظ کر لیے گئے۔',
  'tajweed.noQuizProgress': 'ابھی کوئی کوئز پیش رفت نہیں',
  'tajweed.percentCorrect': '{percent} فیصد درست',
  'tajweed.progressNotStarted': 'پیش رفت: شروع نہیں ہوئی',
  'tajweed.progressCorrect': 'پیش رفت: {correct}/{attempts} درست',
  'tajweed.colourCodedSample': 'رنگوں کے ساتھ نمونہ · {ref}',
  'tajweed.markedWith':
      'نشان زدہ: {code} · {title}۔ رنگ تصدیق شدہ تجوید ایڈیشن کے مطابق ہیں۔',
  'tajweed.practiceQuiz': 'مشقی کوئز',
  'tajweed.correct': 'درست۔ {explanation}',
  'tajweed.notQuite': 'درست نہیں۔ {explanation}',
  'tajweed.nextQuestion': 'اگلا سوال',
  'tajweed.generating': 'تیار ہو رہا ہے…',
  'tajweed.generateQuiz': 'AI سے مزید کوئز بنائیں',
};

/// Resolves a Tajweed string for the active language.
///
/// Falls back to [NoorStrings.t] so shared keys (and any future merge of these
/// tables into `noor_l10n.dart`) keep working. `{name}` placeholders are
/// replaced from [params].
extension TajweedL10nX on BuildContext {
  String tajweed(String key, [Map<String, String> params = const <String, String>{}]) {
    final strings = this.strings;
    var text = strings.t(key);
    for (final entry in params.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
    return text;
  }
}
