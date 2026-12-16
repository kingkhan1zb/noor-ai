import 'noor_l10n.dart';

/// UI strings for the Tafsir and Hadith library screens.
///
/// Keys use the `library.` prefix. The tables are local to this file because
/// `noor_l10n.dart` is owned elsewhere; read them through [LibraryStringsX].
const Map<String, String> libraryStringsEn = <String, String>{
  // Tafsir.
  'library.tafsir.title': 'Tafsir',
  'library.tafsir.ibnKathir': 'Tafsir Ibn Kathir',
  'library.tafsir.attribution': 'Tafsir Ibn Kathir (abridged) via Quran.com',
  'library.tafsir.editionEnglish': 'English · Ibn Kathir',
  'library.tafsir.editionUrdu': 'اردو · بیان القرآن',
  'library.tafsir.editionHindi': 'हिन्दी · Tafsir',
  'library.tafsir.editionIndonesian': 'Bahasa Indonesia · Tafsir',
  'library.tafsir.editionTurkish': 'Türkçe · Tafsir',
  'library.tafsir.urduHeading': 'Bayan ul Quran',
  'library.tafsir.attributionUrdu': 'Bayan ul Quran by Dr. Israr Ahmad via Quran.com',
  'library.tafsir.loading': 'Loading tafsir…',
  'library.tafsir.offline': 'Could not reach Quran.com. Check your connection and try again.',
  'library.tafsir.notFound': 'This tafsir is not available for this ayah yet.',
  'library.tafsir.empty': 'The tafsir for this ayah came back empty.',
  'library.tafsir.retry': 'Try again',
  'library.tafsir.quranComLink': 'Quran.com link',
  'library.tafsir.copyLink': 'Copy link',
  'library.tafsir.linkCopied': 'Link copied.',
  'library.tafsir.verseUnavailable': 'The Qur’an text is still loading.',
  'library.tafsir.ayahLabel': 'Surah {surah} · ayah {ayah}',

  // Hadith library.
  'library.hadith.title': 'Hadith library',
  'library.hadith.subtitle': 'A curated sample from the two most authentic collections.',
  'library.hadith.search': 'Search text, book or narrator',
  'library.hadith.clearSearch': 'Clear search',
  'library.hadith.all': 'All',
  'library.hadith.empty': 'No hadith match your search.',
  'library.hadith.unavailable': 'The hadith library could not be loaded.',
  'library.hadith.retry': 'Retry',
  'library.hadith.count': '{count} narrations',
  'library.hadith.collection': 'Collection',
  'library.hadith.book': 'Book',
  'library.hadith.narrator': 'Narrator',
  'library.hadith.number': 'Number',
  'library.hadith.reference': '{collection} {number}',
  'library.hadith.detailTitle': 'Hadith',
  'library.hadith.copy': 'Copy hadith',
  'library.hadith.copied': 'Hadith copied.',
  'library.hadith.gradeAll': 'All grades',
  'library.hadith.gradeSahih': 'Sahih',
  'library.hadith.gradeHasan': 'Hasan',
  'library.hadith.gradingNote':
      'Grades come from the source dataset: only Bukhari and Muslim are graded Sahih by collection; other narrations are shown ungraded.',
  'library.hadith.short.bukhari': 'Bukhari',
  'library.hadith.short.muslim': 'Muslim',
  'library.hadith.short.nawawi': 'Nawawi',
  'library.hadith.short.abudawud': 'Abu Dawud',
  'library.hadith.short.tirmidhi': 'Tirmidhi',
  'library.hadith.sourceNote':
      'Sample from the open Hadith API. Translations: Muhsin Khan (Bukhari), Abdul Hamid Siddiqui (Muslim).',

  // Guides reachable from the hadith library.
  'library.hadith.explore': 'Explore the library',
  'library.hadith.openJanazah': 'Janazah guide',
  'library.hadith.openSeerah': 'Seerah timeline',

  // Janazah guide.
  'library.janazah.title': 'Janazah guide',
  'library.janazah.subtitle':
      'A gentle, step-by-step companion for the funeral rites of a Muslim.',
  'library.janazah.disclaimerTitle': 'A note before you begin',
  'library.janazah.disclaimer':
      'This guide summarises widely accepted practice. Details differ between schools of law and local custom, so please consult a qualified scholar and your local mosque.',
  'library.janazah.progress': '{done} of {total} steps completed',
  'library.janazah.reset': 'Reset checklist',
  'library.janazah.resetDone': 'Checklist cleared.',
  'library.janazah.copyDua': 'Copy dua',
  'library.janazah.copied': 'Dua copied.',
  'library.janazah.reference': 'Reference',
  'library.janazah.unavailable': 'The Janazah guide could not be loaded.',
  'library.janazah.retry': 'Retry',
  'library.janazah.scholarNote':
      'For rulings on your situation, ask a qualified scholar.',

  // Seerah timeline.
  'library.seerah.title': 'Seerah timeline',
  'library.seerah.subtitle': 'The life of the Prophet ﷺ, from Makkah to Madinah.',
  'library.seerah.search': 'Search events, places or years',
  'library.seerah.empty': 'No events match your search.',
  'library.seerah.eraMakkan': 'Makkan period',
  'library.seerah.eraMadinan': 'Madinan period',
  'library.seerah.eraMakkanCaption': 'Before the Hijra',
  'library.seerah.eraMadinanCaption': 'After the Hijra',
  'library.seerah.beforeHijra': 'Before Hijra',
  'library.seerah.approximate': 'c. = approximate date',
  'library.seerah.eventsCount': '{count} events',
  'library.seerah.location': 'Location',
  'library.seerah.unavailable': 'The Seerah timeline could not be loaded.',
  'library.seerah.retry': 'Retry',

  // Reading plans.
  'library.readingPlans.title': 'Reading plans',
  'library.readingPlans.subtitle':
      'Choose a theme and let the Qur’an answer it, verse by verse.',
  'library.readingPlans.progress': '{read} of {total} verses',
  'library.readingPlans.versesCount': '{count} verses',
  'library.readingPlans.complete': 'Complete, alhamdulillah',
  'library.readingPlans.openPlan': 'Open plan',
  'library.readingPlans.unavailable': 'Reading plans could not be loaded.',
  'library.readingPlans.retry': 'Retry',
  'library.readingPlans.yourProgress': 'Your progress',
  'library.readingPlans.verseOf': 'Verse {index} of {total}',
  'library.readingPlans.markRead': 'Mark as read',
  'library.readingPlans.markUnread': 'Mark as unread',
  'library.readingPlans.read': 'Read',
  'library.readingPlans.next': 'Next verse',
  'library.readingPlans.previous': 'Previous',
  'library.readingPlans.tafsir': 'Tafsir',
  'library.readingPlans.reflection': 'Reflection',
  'library.readingPlans.verseUnavailable': 'The Qur’an text is still loading.',
  'library.readingPlans.finished': 'You reached the end of this plan.',
  'library.readingPlans.finishedHint':
      'Every verse in this theme has been read. Alhamdulillah.',
};

const Map<String, String> libraryStringsUr = <String, String>{
  // Tafsir.
  'library.tafsir.title': 'تفسیر',
  'library.tafsir.ibnKathir': 'تفسیر ابن کثیر',
  'library.tafsir.attribution': 'تفسیر ابن کثیر (مختصر) بذریعہ Quran.com',
  'library.tafsir.editionEnglish': 'English · Ibn Kathir',
  'library.tafsir.editionUrdu': 'اردو · بیان القرآن',
  'library.tafsir.editionHindi': 'हिन्दी · تفسیر',
  'library.tafsir.editionIndonesian': 'Bahasa Indonesia · تفسیر',
  'library.tafsir.editionTurkish': 'Türkçe · تفسیر',
  'library.tafsir.urduHeading': 'بیان القرآن',
  'library.tafsir.attributionUrdu': 'بیان القرآن از ڈاکٹر اسرار احمد بذریعہ Quran.com',
  'library.tafsir.loading': 'تفسیر لوڈ ہو رہی ہے…',
  'library.tafsir.offline': 'Quran.com تک رسائی نہیں ہو سکی۔ اپنا کنکشن دیکھیں اور دوبارہ کوشش کریں۔',
  'library.tafsir.notFound': 'اس آیت کی تفسیر ابھی دستیاب نہیں۔',
  'library.tafsir.empty': 'اس آیت کی تفسیر خالی موصول ہوئی۔',
  'library.tafsir.retry': 'دوبارہ کوشش کریں',
  'library.tafsir.quranComLink': 'Quran.com لنک',
  'library.tafsir.copyLink': 'لنک کاپی کریں',
  'library.tafsir.linkCopied': 'لنک کاپی ہو گیا۔',
  'library.tafsir.verseUnavailable': 'قرآن کا متن ابھی لوڈ ہو رہا ہے۔',
  'library.tafsir.ayahLabel': 'سورہ {surah} · آیت {ayah}',

  // Hadith library.
  'library.hadith.title': 'حدیث لائبریری',
  'library.hadith.subtitle': 'دو مستند ترین مجموعوں سے منتخب نمونہ۔',
  'library.hadith.search': 'متن، کتاب یا راوی تلاش کریں',
  'library.hadith.clearSearch': 'تلاش صاف کریں',
  'library.hadith.all': 'سب',
  'library.hadith.empty': 'آپ کی تلاش سے کوئی حدیث نہیں ملی۔',
  'library.hadith.unavailable': 'حدیث لائبریری لوڈ نہیں ہو سکی۔',
  'library.hadith.retry': 'دوبارہ کوشش کریں',
  'library.hadith.count': '{count} روایات',
  'library.hadith.collection': 'مجموعہ',
  'library.hadith.book': 'کتاب',
  'library.hadith.narrator': 'راوی',
  'library.hadith.number': 'نمبر',
  'library.hadith.reference': '{collection} {number}',
  'library.hadith.detailTitle': 'حدیث',
  'library.hadith.copy': 'حدیث کاپی کریں',
  'library.hadith.copied': 'حدیث کاپی ہو گئی۔',
  'library.hadith.gradeAll': 'تمام درجات',
  'library.hadith.gradeSahih': 'صحیح',
  'library.hadith.gradeHasan': 'حسن',
  'library.hadith.gradingNote':
      'درجات ماخذ ڈیٹاسیٹ سے ہیں: صرف بخاری و مسلم مجموعے کے اعتبار سے صحیح ہیں؛ دیگر روایات بغیر درجہ دکھائی جاتی ہیں۔',
  'library.hadith.short.bukhari': 'بخاری',
  'library.hadith.short.muslim': 'مسلم',
  'library.hadith.short.nawawi': 'نووی',
  'library.hadith.short.abudawud': 'ابو داؤد',
  'library.hadith.short.tirmidhi': 'ترمذی',
  'library.hadith.sourceNote':
      'اوپن حدیث API سے نمونہ۔ تراجم: محسن خان (بخاری)، عبدالحمید صدیقی (مسلم)۔',

  // Guides reachable from the hadith library.
  'library.hadith.explore': 'لائبریری دیکھیں',
  'library.hadith.openJanazah': 'جنازہ رہنما',
  'library.hadith.openSeerah': 'سیرت ٹائم لائن',

  // Janazah guide.
  'library.janazah.title': 'جنازہ رہنما',
  'library.janazah.subtitle': 'مسلمان کے جنازے کے احکام کے لیے قدم بہ قدم نرم رہنما۔',
  'library.janazah.disclaimerTitle': 'شروع کرنے سے پہلے',
  'library.janazah.disclaimer':
      'یہ رہنما عام طور پر تسلیم شدہ طریقہ خلاصہ کرتا ہے۔ فقہی مکاتب اور مقامی رواج میں تفصیل مختلف ہو سکتی ہے، اس لیے کسی مستند عالم اور اپنی مسجد سے رجوع کریں۔',
  'library.janazah.progress': '{total} میں سے {done} مراحل مکمل',
  'library.janazah.reset': 'چیک لسٹ دوبارہ ترتیب دیں',
  'library.janazah.resetDone': 'چیک لسٹ صاف ہو گئی۔',
  'library.janazah.copyDua': 'دعا کاپی کریں',
  'library.janazah.copied': 'دعا کاپی ہو گئی۔',
  'library.janazah.reference': 'حوالہ',
  'library.janazah.unavailable': 'جنازہ رہنما لوڈ نہیں ہو سکا۔',
  'library.janazah.retry': 'دوبارہ کوشش کریں',
  'library.janazah.scholarNote': 'اپنی صورت حال کے حکم کے لیے کسی مستند عالم سے پوچھیں۔',

  // Seerah timeline.
  'library.seerah.title': 'سیرت ٹائم لائن',
  'library.seerah.subtitle': 'نبی ﷺ کی زندگی، مکہ سے مدینہ تک۔',
  'library.seerah.search': 'واقعات، مقامات یا سال تلاش کریں',
  'library.seerah.empty': 'آپ کی تلاش سے کوئی واقعہ نہیں ملا۔',
  'library.seerah.eraMakkan': 'مکی دور',
  'library.seerah.eraMadinan': 'مدنی دور',
  'library.seerah.eraMakkanCaption': 'ہجرت سے پہلے',
  'library.seerah.eraMadinanCaption': 'ہجرت کے بعد',
  'library.seerah.beforeHijra': 'ہجرت سے پہلے',
  'library.seerah.approximate': 'تقریباً = اندازاً تاریخ',
  'library.seerah.eventsCount': '{count} واقعات',
  'library.seerah.location': 'مقام',
  'library.seerah.unavailable': 'سیرت ٹائم لائن لوڈ نہیں ہو سکی۔',
  'library.seerah.retry': 'دوبارہ کوشش کریں',

  // Reading plans.
  'library.readingPlans.title': 'مطالعہ کے منصوبے',
  'library.readingPlans.subtitle': 'کوئی موضوع چنیں اور قرآن کو آیت بہ آیت جواب دینے دیں۔',
  'library.readingPlans.progress': '{total} میں سے {read} آیات',
  'library.readingPlans.versesCount': '{count} آیات',
  'library.readingPlans.complete': 'مکمل، الحمدللہ',
  'library.readingPlans.openPlan': 'منصوبہ کھولیں',
  'library.readingPlans.unavailable': 'مطالعہ کے منصوبے لوڈ نہیں ہو سکے۔',
  'library.readingPlans.retry': 'دوبارہ کوشش کریں',
  'library.readingPlans.yourProgress': 'آپ کی پیش رفت',
  'library.readingPlans.verseOf': '{total} میں سے آیت {index}',
  'library.readingPlans.markRead': 'پڑھی ہوئی نشان زد کریں',
  'library.readingPlans.markUnread': 'نہ پڑھی ہوئی نشان زد کریں',
  'library.readingPlans.read': 'پڑھی گئی',
  'library.readingPlans.next': 'اگلی آیت',
  'library.readingPlans.previous': 'پچھلی',
  'library.readingPlans.tafsir': 'تفسیر',
  'library.readingPlans.reflection': 'غور و فکر',
  'library.readingPlans.verseUnavailable': 'قرآن کا متن ابھی لوڈ ہو رہا ہے۔',
  'library.readingPlans.finished': 'آپ اس منصوبے کے اختتام تک پہنچ گئے۔',
  'library.readingPlans.finishedHint': 'اس موضوع کی ہر آیت پڑھ لی گئی۔ الحمدللہ۔',
};

/// Looks up a `library.` key, fills `{name}` placeholders and falls back to
/// [NoorStrings.t] for keys defined elsewhere.
extension LibraryStringsX on NoorStrings {
  String library(
    String key, [
    Map<String, Object> values = const <String, Object>{},
  ]) {
    var text = t(key);
    for (final entry in values.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return text;
  }
}
