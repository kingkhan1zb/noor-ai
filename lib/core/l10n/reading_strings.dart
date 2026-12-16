import 'package:flutter/widgets.dart';

import 'noor_l10n.dart';

/// Reading-flow UI strings (reader, surah list, Qur'an search, share card).
///
/// Kept beside [NoorStrings] so the reading feature can grow without touching
/// the shared table. Qur'an text, surah names and the "Noor AI" brand are
/// content and never routed through here.
///
/// Values may contain `{name}` placeholders filled by [readingString].
const Map<String, String> readingStringsEn = <String, String>{
  // Reader
  'reading.title': 'Reading',
  'reading.surahUnavailable':
      'This surah is not available in the bundled verified text.',
  'reading.adjustTextTheme': 'Adjust text and theme',
  'reading.playVerseRange': 'Play a verse range',
  'reading.moreOptions': 'More options',
  'reading.jumpToLastRead': 'Jump to last read',
  'reading.verifiedSources': 'Verified data sources',
  'reading.ayahs': 'ayahs',
  'reading.meaning': 'Meaning',
  'reading.transliteration': 'Transliteration',
  'reading.both': 'Both',
  'reading.arabicOnly': 'Arabic only',
  'reading.verseSemantics':
      'Surah {surah} verse {verse}. Tap to mark as last read.',
  'reading.removeBookmark': 'Remove bookmark',
  'reading.bookmarkVerse': 'Bookmark this verse',
  'reading.bookmarkCollection': 'Bookmark collection',
  'reading.collectionNameHint': 'Collection name',
  'reading.collectionGeneral': 'General',
  'reading.allCollections': 'All collections',
  'reading.addNote': 'Add a note',
  'reading.editNote': 'Edit note',
  'reading.noteHint': 'Write your reflection on this ayah…',
  'reading.saveNote': 'Save note',
  'reading.deleteNote': 'Delete note',
  'reading.noteColor': 'Highlight colour',
  'reading.noteColorGold': 'Gold',
  'reading.noteColorEmerald': 'Emerald',
  'reading.noteColorLapis': 'Lapis',
  'reading.noteColorRose': 'Rose',
  'reading.myNotes': 'My notes',
  'reading.noNotesTitle': 'No notes yet',
  'reading.noNotesBody':
      'Tap the note icon beside any ayah to save a reflection or a highlight.',
  'reading.notesCount': '{count} notes',
  'reading.save': 'Save',
  'reading.delete': 'Delete',
  'reading.playRecitation': 'Play verified recitation',
  'reading.shareVerse': 'Share this verse',
  'reading.sajdah': 'Sajdah',
  'reading.chooseReciter': 'Choose reciter',
  'reading.previousVerse': 'Previous verse',
  'reading.pause': 'Pause',
  'reading.resume': 'Resume',
  'reading.nextVerse': 'Next verse',
  'reading.stop': 'Stop',
  'reading.availableOffline': 'Available offline',
  'reading.downloading': 'Downloading…',
  'reading.downloadAyah': 'Download this ayah',
  'reading.downloadSurah': 'Download surah',
  'reading.deleteSurahDownload': 'Delete surah download',
  'reading.surahAvailableOffline': 'Available offline',
  'reading.downloadingSurah': 'Downloading {done} of {total}…',
  'reading.surahPartialOffline': '{done} of {total} ayahs available offline',
  'reading.readingDisplay': 'Reading display',
  'reading.readingDisplayBody':
      'A mushaf-like page: adjust type size and the day or night mood.',
  'reading.arabicTextSize': 'Arabic text size: {size}',
  'reading.night': 'Night',
  'reading.day': 'Day',
  'reading.playVerses': 'Play verses {start}–{end}',
  'reading.surahRange': 'Surah {surah} · {start}–{end}',
  'reading.recitationFollowsRefs':
      'Recitation audio follows the verified verse references you select.',
  'reading.fromVerse': 'From verse',
  'reading.toVerse': 'To verse',
  'reading.script': 'Qur’an script',
  'reading.scriptUthmani': 'Uthmani',
  'reading.scriptIndoPak': 'IndoPak',
  'reading.scriptIndoPakBadge': 'IndoPak',

  // Reader · translations, word-by-word and surah audio
  'reading.translationEdition': 'Translation',
  'reading.chooseTranslation': 'Choose translation',
  'reading.translationEnglish': 'English · Saheeh International',
  'reading.translationUrJalandhry': 'Urdu · Fateh Muhammad Jalandhari',
  'reading.translationUrJunagarhi': 'Urdu · Muhammad Junagarhi',
  'reading.translationIndonesian': 'Bahasa Indonesia · Kemenag',
  'reading.translationTurkish': 'Türkçe · Diyanet',
  'reading.translationPersian': 'فارسی · Ansarian',
  'reading.wordByWord': 'Word by word',
  'reading.wordByWordBody': 'Tap any Arabic word to see its transliteration and meaning.',
  'reading.wordTransliteration': 'Transliteration',
  'reading.wordMeaning': 'Meaning',
  'reading.wordNoMeaning': 'No meaning is stored for this word.',
  'reading.wordsMismatch':
      'The stored word list for this verse does not line up exactly; here is the full verse.',
  'reading.verseWords': 'Verse words',
  'reading.playSurah': 'Play surah',
  'reading.playingSurah': 'Playing Surah {surah}',
  'reading.ayahProgress': 'Ayah {verse} of {total}',
  'reading.repeat': 'Repeat',
  'reading.repeatOff': 'No repeat',
  'reading.repeatInfinite': 'Repeat ∞',
  'reading.repeatTimes': 'Repeat {times}×',
  'reading.repeatRange': 'Repeat this range',
  'reading.playbackSpeed': 'Speed',
  'reading.sleepTimer': 'Sleep timer',
  'reading.sleepTimerOff': 'Off',
  'reading.sleepMinutes': '{minutes} minutes',
  'reading.sleepRemaining': '{time} left',

  // Surah list
  'reading.readQuran': 'Read the Qur’an',
  'reading.searchQuran': 'Search the Qur’an',
  'reading.sortSurahs': 'Sort surahs',
  'reading.sortRevelationOrder': 'Revelation order',
  'reading.sortAlphabetical': 'Alphabetical',
  'reading.sortStartingJuz': 'Starting juz',
  'reading.sortRevelationType': 'Revelation type',
  'reading.sortLabelRevelationOrder': 'revelation order',
  'reading.sortLabelAlphabetical': 'alphabetical',
  'reading.sortLabelJuz': 'by juz',
  'reading.sortLabelRevelationType': 'by revelation type',
  'reading.chooseSurah': 'Choose a surah',
  'reading.verifiedUthmani':
      'Verified Uthmani text with Saheeh International meanings.',
  'reading.searchHint': 'Search name, meaning or number',
  'reading.filterAll': 'All',
  'reading.meccan': 'Meccan',
  'reading.medinan': 'Medinan',
  'reading.bookmarked': 'Bookmarked',
  'reading.surahs': 'surahs',
  'reading.lastRead': 'Last read',

  // Qur'an search
  'reading.searchHintDetail': 'Arabic, meaning, surah or 2:255',
  'reading.clearSearch': 'Clear search',
  'reading.preparingIndex': 'Preparing the Qur’an index…',
  'reading.searchFullQuran': 'Search the full Qur’an',
  'reading.noMatchesFor': 'No matches for “{query}”',
  'reading.showingMatches': 'Showing {shown} of {total} matches',
  'reading.matchCountOne': '{total} match',
  'reading.matchCountMany': '{total} matches',
  'reading.verses': 'verses',
  'reading.searchEmptyMessage': 'Find any ayah by Arabic text, English meaning, transliteration, surah name, or a reference like 2:255.',
  'reading.noMatches': 'No matches',
  'reading.nothingMatched': 'Nothing matched “{query}”. Try a shorter word or a reference like 2:255.',
  'reading.searchResultSemantics': '{surah} ayah {verse}',
  'reading.ayah': 'Ayah',

  // Share card
  'reading.verseCardSemantics': 'Verse card: {surah} {surahNumber}:{verse}',
  'reading.copyText': 'Copy text',
  'reading.verseCopied': 'Verse copied to the clipboard',
};

const Map<String, String> readingStringsUr = <String, String>{
  // Reader
  'reading.title': 'تلاوت',
  'reading.surahUnavailable': 'یہ سورت شامل تصدیق شدہ متن میں دستیاب نہیں۔',
  'reading.adjustTextTheme': 'متن اور تھیم تبدیل کریں',
  'reading.playVerseRange': 'آیات کی حد چلائیں',
  'reading.moreOptions': 'مزید اختیارات',
  'reading.jumpToLastRead': 'آخری تلاوت پر جائیں',
  'reading.verifiedSources': 'تصدیق شدہ ڈیٹا کے ذرائع',
  'reading.ayahs': 'آیات',
  'reading.meaning': 'ترجمہ',
  'reading.transliteration': 'تلفظ',
  'reading.both': 'دونوں',
  'reading.arabicOnly': 'صرف عربی',
  'reading.verseSemantics': 'سورہ {surah}، آیت {verse}۔ آخری تلاوت کے طور پر نشان زد کرنے کے لیے ٹیپ کریں۔',
  'reading.removeBookmark': 'بک مارک ہٹائیں',
  'reading.bookmarkVerse': 'اس آیت کو بک مارک کریں',
  'reading.bookmarkCollection': 'بک مارک مجموعہ',
  'reading.collectionNameHint': 'مجموعے کا نام',
  'reading.collectionGeneral': 'عمومی',
  'reading.allCollections': 'تمام مجموعے',
  'reading.addNote': 'نوٹ شامل کریں',
  'reading.editNote': 'نوٹ میں ترمیم کریں',
  'reading.noteHint': 'اس آیت پر اپنا تاثر لکھیں…',
  'reading.saveNote': 'نوٹ محفوظ کریں',
  'reading.deleteNote': 'نوٹ حذف کریں',
  'reading.noteColor': 'نمایاں رنگ',
  'reading.noteColorGold': 'سنہری',
  'reading.noteColorEmerald': 'زمردی',
  'reading.noteColorLapis': 'لاجوردی',
  'reading.noteColorRose': 'گلاب',
  'reading.myNotes': 'میرے نوٹس',
  'reading.noNotesTitle': 'ابھی کوئی نوٹ نہیں',
  'reading.noNotesBody':
      'کسی بھی آیت کے پاس نوٹ کے نشان پر ٹیپ کریں تاکہ تاثر یا نمایاں رنگ محفوظ ہو سکے۔',
  'reading.notesCount': '{count} نوٹ',
  'reading.save': 'محفوظ کریں',
  'reading.delete': 'حذف کریں',
  'reading.playRecitation': 'تصدیق شدہ تلاوت چلائیں',
  'reading.shareVerse': 'یہ آیت شیئر کریں',
  'reading.sajdah': 'سجدہ',
  'reading.chooseReciter': 'قاری منتخب کریں',
  'reading.previousVerse': 'پچھلی آیت',
  'reading.pause': 'روکیں',
  'reading.resume': 'جاری رکھیں',
  'reading.nextVerse': 'اگلی آیت',
  'reading.stop': 'بند کریں',
  'reading.availableOffline': 'آف لائن دستیاب',
  'reading.downloading': 'ڈاؤن لوڈ ہو رہا ہے…',
  'reading.downloadAyah': 'یہ آیت ڈاؤن لوڈ کریں',
  'reading.downloadSurah': 'سورت ڈاؤن لوڈ کریں',
  'reading.deleteSurahDownload': 'سورت کی ڈاؤن لوڈ حذف کریں',
  'reading.surahAvailableOffline': 'آف لائن دستیاب',
  'reading.downloadingSurah': 'ڈاؤن لوڈ: {done} از {total}…',
  'reading.surahPartialOffline': '{total} میں سے {done} آیات آف لائن دستیاب',
  'reading.readingDisplay': 'پڑھنے کا انداز',
  'reading.readingDisplayBody':
      'مصحف جیسا صفحہ: متن کا سائز اور دن یا رات کا انداز بدلیں۔',
  'reading.arabicTextSize': 'عربی متن کا سائز: {size}',
  'reading.night': 'رات',
  'reading.day': 'دن',
  'reading.playVerses': 'آیات {start}–{end} چلائیں',
  'reading.surahRange': 'سورہ {surah} · {start}–{end}',
  'reading.recitationFollowsRefs': 'تلاوت کی آڈیو آپ کی منتخب کردہ تصدیق شدہ آیات کے حوالوں کے مطابق چلتی ہے۔',
  'reading.fromVerse': 'کس آیت سے',
  'reading.toVerse': 'کس آیت تک',
  'reading.script': 'قرآنی رسم الخط',
  'reading.scriptUthmani': 'عثمانی',
  'reading.scriptIndoPak': 'انڈوپاک',
  'reading.scriptIndoPakBadge': 'انڈوپاک',

  // Reader · translations, word-by-word and surah audio
  'reading.translationEdition': 'ترجمہ',
  'reading.chooseTranslation': 'ترجمہ منتخب کریں',
  'reading.translationEnglish': 'انگریزی · صحیح انٹرنیشنل',
  'reading.translationUrJalandhry': 'اردو · فتح محمد جالندھری',
  'reading.translationUrJunagarhi': 'اردو · محمد جوناگڑھی',
  'reading.translationIndonesian': 'انڈونیشیائی · کیمیناگ',
  'reading.translationTurkish': 'ترکی · دیانت',
  'reading.translationPersian': 'فارسی · انصاریان',
  'reading.wordByWord': 'لفظ بہ لفظ',
  'reading.wordByWordBody': 'کسی بھی عربی لفظ پر ٹیپ کریں تاکہ اس کا تلفظ اور مفہوم دکھائی دے۔',
  'reading.wordTransliteration': 'تلفظ',
  'reading.wordMeaning': 'مفہوم',
  'reading.wordNoMeaning': 'اس لفظ کا مفہوم محفوظ نہیں ہے۔',
  'reading.wordsMismatch': 'اس آیت کی محفوظ الفاظ کی فہرست بالکل مطابق نہیں؛ پوری آیت کے الفاظ یہ ہیں۔',
  'reading.verseWords': 'آیت کے الفاظ',
  'reading.playSurah': 'سورت چلائیں',
  'reading.playingSurah': 'سورہ {surah} چل رہی ہے',
  'reading.ayahProgress': 'آیت {verse} از {total}',
  'reading.repeat': 'دہرائیں',
  'reading.repeatOff': 'دہرائیں نہیں',
  'reading.repeatInfinite': '∞ دہرائیں',
  'reading.repeatTimes': '{times}× دہرائیں',
  'reading.repeatRange': 'اس حد کو دہرائیں',
  'reading.playbackSpeed': 'رفتار',
  'reading.sleepTimer': 'نیند کا ٹائمر',
  'reading.sleepTimerOff': 'بند',
  'reading.sleepMinutes': '{minutes} منٹ',
  'reading.sleepRemaining': '{time} باقی',

  // Surah list
  'reading.readQuran': 'قرآن پڑھیں',
  'reading.searchQuran': 'قرآن میں تلاش کریں',
  'reading.sortSurahs': 'سورتیں ترتیب دیں',
  'reading.sortRevelationOrder': 'نزول کی ترتیب',
  'reading.sortAlphabetical': 'حروفِ تہجی',
  'reading.sortStartingJuz': 'ابتدائی پارہ',
  'reading.sortRevelationType': 'نزول کی قسم',
  'reading.sortLabelRevelationOrder': 'نزول کی ترتیب',
  'reading.sortLabelAlphabetical': 'حروفِ تہجی',
  'reading.sortLabelJuz': 'پارے کے مطابق',
  'reading.sortLabelRevelationType': 'نزول کی قسم کے مطابق',
  'reading.chooseSurah': 'سورت منتخب کریں',
  'reading.verifiedUthmani':
      'تصدیق شدہ عثمانی متن، صحیح انٹرنیشنل ترجمے کے ساتھ۔',
  'reading.searchHint': 'نام، مفہوم یا نمبر تلاش کریں',
  'reading.filterAll': 'سب',
  'reading.meccan': 'مکی',
  'reading.medinan': 'مدنی',
  'reading.bookmarked': 'بک مارک شدہ',
  'reading.surahs': 'سورتیں',
  'reading.lastRead': 'آخری تلاوت',

  // Qur'an search
  'reading.searchHintDetail': 'عربی، مفہوم، سورت یا 2:255',
  'reading.clearSearch': 'تلاش صاف کریں',
  'reading.preparingIndex': 'قرآن کی فہرست تیار ہو رہی ہے…',
  'reading.searchFullQuran': 'پورے قرآن میں تلاش کریں',
  'reading.noMatchesFor': '“{query}” کے لیے کوئی مماثلت نہیں',
  'reading.showingMatches': '{total} مماثلتوں میں سے {shown} دکھائی جا رہی ہیں',
  'reading.matchCountOne': '{total} مماثلت',
  'reading.matchCountMany': '{total} مماثلتیں',
  'reading.verses': 'آیات',
  'reading.searchEmptyMessage': 'کسی بھی آیت کو عربی متن، انگریزی مفہوم، تلفظ، سورت کے نام یا 2:255 جیسے حوالے سے تلاش کریں۔',
  'reading.noMatches': 'کوئی مماثلت نہیں',
  'reading.nothingMatched': '“{query}” سے کچھ مطابقت نہیں ہوئی۔ کوئی چھوٹا لفظ یا 2:255 جیسا حوالہ آزمائیں۔',
  'reading.searchResultSemantics': '{surah}، آیت {verse}',
  'reading.ayah': 'آیت',

  // Share card
  'reading.verseCardSemantics': 'آیت کا کارڈ: {surah} {surahNumber}:{verse}',
  'reading.copyText': 'متن کاپی کریں',
  'reading.verseCopied': 'آیت کلپ بورڈ پر کاپی ہو گئی',
};

/// Resolves a reading string for the active language.
///
/// Shared keys already present in [NoorStrings] (such as `common.close`) win;
/// otherwise the reading tables are consulted, falling back to English.
/// `{name}` placeholders in [values] are filled in afterwards.
String readingString(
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

/// Display label for a surah's revelation type (`Meccan`/`Medinan`).
String readingRevelationType(BuildContext context, String type) =>
    switch (type) {
      'Meccan' => readingString(context, 'reading.meccan'),
      'Medinan' => readingString(context, 'reading.medinan'),
      _ => type,
    };

extension ReadingL10nX on BuildContext {
  /// Shorthand for [readingString] on this context.
  String reading(String key, [Map<String, Object>? values]) =>
      readingString(this, key, values);
}
