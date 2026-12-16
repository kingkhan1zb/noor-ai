import 'noor_l10n.dart';

/// English UI strings for the Hifz practice tools (recite check, vocabulary
/// flashcards, similar-verse warnings and word audio).
///
/// Kept separate from [NoorStrings] like the other feature tables. Keys are
/// prefixed with `practice.` and placeholders use `{name}` syntax. Look them
/// up with the [PracticeStringsLookup.practice] extension.
const Map<String, String> practiceStringsEn = <String, String>{
  // Recite & check
  'practice.recite.title': 'Recite & check',
  'practice.recite.subtitle':
      'Speak the ayah and compare it with the written text.',
  'practice.recite.chooseVerse': 'Choose a verse',
  'practice.recite.due': 'Due verses',
  'practice.recite.fromPlan': 'From a plan',
  'practice.recite.planRange': '{name} · verses {start}–{end}',
  'practice.recite.pickSurah': 'Surah',
  'practice.recite.pickAyah': 'Ayah',
  'practice.recite.noVerse': 'Pick a verse to begin.',
  'practice.recite.noQuran': 'The Qur’an text is not loaded yet.',
  'practice.recite.record': 'Start recording',
  'practice.recite.stop': 'Stop & check',
  'practice.recite.transcribing': 'Transcribing…',
  'practice.recite.listening': 'Listening… say the ayah',
  'practice.recite.transcript': 'What we heard',
  'practice.recite.accuracy': '{percent}% words matched',
  'practice.recite.matchedCount': '{count} of {total} words matched',
  'practice.recite.legendMatched': 'Matched',
  'practice.recite.legendMissing': 'Missing',
  'practice.recite.legendReplaced': 'Different',
  'practice.recite.extraWords': 'Extra words heard',
  'practice.recite.disclaimer': 'This is an approximate check of what was heard, not a tajweed grade. Always verify with your teacher.',
  'practice.recite.tryAgain': 'Recite again',
  'practice.recite.unsupported':
      'Voice input is available in the mobile apps only.',
  'practice.recite.notConfigured':
      'Voice input is not configured. Add a Groq API key to .env.',
  'practice.recite.permission': 'Microphone permission was not granted.',
  'practice.recite.empty': 'Nothing was heard. Try again.',
  'practice.recite.network':
      'Transcription failed. Check your connection and try again.',
  'practice.recite.failed': 'Transcription failed: {reason}',
  'practice.recite.spokenAs': 'heard: {word}',
  'practice.recite.verseRef': 'Surah {surah} · Ayah {ayah}',

  // Vocabulary flashcards
  'practice.vocab.title': 'Word flashcards',
  'practice.vocab.subtitle':
      'The most frequent Qur’an words, with spaced repetition.',
  'practice.vocab.loading': 'Building your deck…',
  'practice.vocab.learned': 'Learned',
  'practice.vocab.dueToday': 'Due today',
  'practice.vocab.streak': 'Day streak',
  'practice.vocab.session': 'Today’s session',
  'practice.vocab.progress': '{index} of {total}',
  'practice.vocab.reveal': 'Show meaning',
  'practice.vocab.meaning': 'Meaning',
  'practice.vocab.transliteration': 'Transliteration',
  'practice.vocab.occurrences': 'Appears {count} times',
  'practice.vocab.example': 'Example: {reference}',
  'practice.vocab.again': 'Again',
  'practice.vocab.good': 'Good',
  'practice.vocab.easy': 'Easy',
  'practice.vocab.sessionDone': 'Session complete',
  'practice.vocab.sessionDoneBody':
      'You reviewed {count} words. Come back tomorrow for the next batch.',
  'practice.vocab.emptyTitle': 'All caught up',
  'practice.vocab.emptyBody':
      'No words are due right now. New cards will appear as you progress.',
  'practice.vocab.loadError': 'The word list could not be loaded.',
  'practice.vocab.deckSize': '{count} words in your deck',
  'practice.vocab.finish': 'Done',
  'practice.vocab.restart': 'Study more',

  // Similar verses (mutashabihat)
  'practice.similar.title': 'Similar verses',
  'practice.similar.badge': 'Similar verses: {count}',
  'practice.similar.empty': 'No strongly similar verses found.',
  'practice.similar.subtitle':
      'Verses that share wording are easy to mix up. Review them together.',
  'practice.similar.score': '{percent}% similar',
  'practice.similar.toolTitle': 'Similar verses',
  'practice.similar.toolBody': 'Check your verses against look-alike ayahs.',

  // Word-by-word audio
  'practice.wordAudio.play': 'Play word audio',
  'practice.wordAudio.unavailable': 'Audio is unavailable in this environment.',
};

/// Urdu UI strings for the practice tools. Mirrors [practiceStringsEn] key
/// for key.
const Map<String, String> practiceStringsUr = <String, String>{
  // Recite & check
  'practice.recite.title': 'پڑھ کر جانچیں',
  'practice.recite.subtitle': 'آیت بولیں اور اسے لکھے ہوئے متن سے موازنہ کریں۔',
  'practice.recite.chooseVerse': 'آیت منتخب کریں',
  'practice.recite.due': 'باقی آیات',
  'practice.recite.fromPlan': 'منصوبے سے',
  'practice.recite.planRange': '{name} · آیات {start}–{end}',
  'practice.recite.pickSurah': 'سورۃ',
  'practice.recite.pickAyah': 'آیت',
  'practice.recite.noVerse': 'شروع کرنے کے لیے کوئی آیت منتخب کریں۔',
  'practice.recite.noQuran': 'قرآن کا متن ابھی لوڈ نہیں ہوا۔',
  'practice.recite.record': 'ریکارڈنگ شروع کریں',
  'practice.recite.stop': 'روکیں اور جانچیں',
  'practice.recite.transcribing': 'سنی ہوئی بات لکھی جا رہی ہے…',
  'practice.recite.listening': 'سن رہے ہیں… آیت بولیں',
  'practice.recite.transcript': 'جو ہم نے سنا',
  'practice.recite.accuracy': '{percent}% الفاظ میل کھائے',
  'practice.recite.matchedCount': '{total} میں سے {count} الفاظ میل کھائے',
  'practice.recite.legendMatched': 'میل کھایا',
  'practice.recite.legendMissing': 'چھوٹ گیا',
  'practice.recite.legendReplaced': 'مختلف',
  'practice.recite.extraWords': 'اضافی الفاظ سنے گئے',
  'practice.recite.disclaimer': 'یہ صرف سنے گئے الفاظ کا تخمینی موازنہ ہے، تجوید کی درجہ بندی نہیں۔ ہمیشہ اپنے استاد سے تصدیق کریں۔',
  'practice.recite.tryAgain': 'دوبارہ پڑھیں',
  'practice.recite.unsupported': 'آواز کی سہولت صرف موبائل ایپ میں دستیاب ہے۔',
  'practice.recite.notConfigured':
      'آواز کی سہولت کنفیگر نہیں۔ .env میں Groq API کلید شامل کریں۔',
  'practice.recite.permission': 'مائیکروفون کی اجازت نہیں ملی۔',
  'practice.recite.empty': 'کچھ سنائی نہیں دیا۔ دوبارہ کوشش کریں۔',
  'practice.recite.network':
      'آواز کو متن میں بدلنا ناکام۔ اپنا کنکشن چیک کریں اور دوبارہ کوشش کریں۔',
  'practice.recite.failed': 'آواز کو متن میں بدلنا ناکام: {reason}',
  'practice.recite.spokenAs': 'سنا: {word}',
  'practice.recite.verseRef': 'سورۃ {surah} · آیت {ayah}',

  // Vocabulary flashcards
  'practice.vocab.title': 'الفاظ کے فلیش کارڈز',
  'practice.vocab.subtitle':
      'قرآن کے سب سے کثرت سے آنے والے الفاظ، وقفے وقفے سے دہرائی کے ساتھ۔',
  'practice.vocab.loading': 'آپ کا ڈیک بن رہا ہے…',
  'practice.vocab.learned': 'سیکھے گئے',
  'practice.vocab.dueToday': 'آج باقی',
  'practice.vocab.streak': 'دن کا تسلسل',
  'practice.vocab.session': 'آج کا سیشن',
  'practice.vocab.progress': '{total} میں سے {index}',
  'practice.vocab.reveal': 'معنی دکھائیں',
  'practice.vocab.meaning': 'معنی',
  'practice.vocab.transliteration': 'تلفظ',
  'practice.vocab.occurrences': '{count} بار آیا',
  'practice.vocab.example': 'مثال: {reference}',
  'practice.vocab.again': 'دوبارہ',
  'practice.vocab.good': 'ٹھیک',
  'practice.vocab.easy': 'آسان',
  'practice.vocab.sessionDone': 'سیشن مکمل',
  'practice.vocab.sessionDoneBody':
      'آپ نے {count} الفاظ دہرائے۔ اگلے بیچ کے لیے کل دوبارہ آئیں۔',
  'practice.vocab.emptyTitle': 'سب مکمل',
  'practice.vocab.emptyBody':
      'ابھی کوئی لفظ باقی نہیں۔ جیسے جیسے آپ آگے بڑھیں گے نئے کارڈز آئیں گے۔',
  'practice.vocab.loadError': 'الفاظ کی فہرست لوڈ نہ ہو سکی۔',
  'practice.vocab.deckSize': 'آپ کے ڈیک میں {count} الفاظ',
  'practice.vocab.finish': 'مکمل',
  'practice.vocab.restart': 'مزید پڑھیں',

  // Similar verses (mutashabihat)
  'practice.similar.title': 'ملتی جلتی آیات',
  'practice.similar.badge': 'ملتی جلتی آیات: {count}',
  'practice.similar.empty': 'کوئی بہت ملتی جلتی آیت نہیں ملی۔',
  'practice.similar.subtitle': 'جن آیات کے الفاظ ملتے ہیں وہ آسانی سے گڈمڈ ہو سکتی ہیں۔ انہیں ساتھ دیکھیں۔',
  'practice.similar.score': '{percent}% مماثلت',
  'practice.similar.toolTitle': 'ملتی جلتی آیات',
  'practice.similar.toolBody': 'اپنی آیات کو ہم شکل آیات سے موازنہ کریں۔',

  // Word-by-word audio
  'practice.wordAudio.play': 'لفظ کی آواز چلائیں',
  'practice.wordAudio.unavailable': 'اس ماحول میں آواز دستیاب نہیں۔',
};

/// Looks up a `practice.` key for the active language.
///
/// The table is not registered inside [NoorStrings], so this extension picks
/// the Urdu or English map itself and falls back to English for the other
/// interface languages.
extension PracticeStringsLookup on NoorStrings {
  String practice(
    String key, [
    Map<String, Object> values = const <String, Object>{},
  ]) {
    final table = language == AppLanguage.urdu
        ? practiceStringsUr
        : practiceStringsEn;
    var text = table[key] ?? practiceStringsEn[key] ?? key;
    for (final entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return text;
  }
}
