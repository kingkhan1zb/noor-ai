import 'noor_l10n.dart';

/// UI strings owned by the companion, recitations and shell screens.
///
/// Kept next to [NoorStrings] (rather than inside it) so those screens can be
/// localised without touching the shared table. Arabic Qur'an text, surah
/// names and user/AI generated content never go through here.
const Map<String, String> miscStringsEn = <String, String>{
  // Bottom navigation.
  'misc.nav.home': 'Home',
  'misc.nav.read': 'Read',
  'misc.nav.tajweed': 'Tajweed',
  'misc.nav.hifz': 'Hifz',
  'misc.nav.ai': 'AI',
  'misc.nav.settings': 'Settings',

  // Study companion.
  'misc.companion.title': 'Study companion',
  'misc.companion.introTitle': 'A plan shaped by your progress',
  'misc.companion.introBody': 'Planning, pacing and Tajweed practice — never religious rulings.',
  'misc.companion.askPlan': 'Ask for a study plan',
  'misc.companion.hint': 'e.g. Help me review my due verses in 20 minutes',
  'misc.companion.generate': 'Generate daily plan',
  'misc.companion.generating': 'Generating…',
  'misc.companion.fallback': 'Fallback: {reason}',
  'misc.companion.recentPlans': 'Recent plans',
  'misc.companion.cachedOffline': 'Cached for offline use',
  'misc.companion.noPlans': 'No generated plans yet. Your plans are cached for offline use.',
  'misc.companion.steps': 'steps',
  'misc.companion.minutes': 'min',
  'misc.companion.surahFallback': 'Surah {number}',
  'misc.companion.revisionTip': 'Revision tip',
  'misc.companion.suggestedRanges': 'Suggested reading ranges',
  'misc.companion.datasetNote':
      'The assistant cannot write Quranic text. All verses and audio come from the bundled verified dataset and CDN.',
  'misc.companion.source.llm': 'LLM',
  'misc.companion.source.local': 'LOCAL',

  // Recitations.
  'misc.recitations.title': 'My recitations',
  'misc.recitations.refresh': 'Refresh',
  'misc.recitations.storageTitle': 'Media storage is not configured',
  'misc.recitations.storageBody':
      'Add SUPABASE_URL and a Supabase publishable key to .env, then restart the app.',
  'misc.recitations.savedTitle': 'Saved recordings',
  'misc.recitations.savedSubtitle': 'Private to your account · never sent to the AI companion',
  'misc.recitations.empty': 'Nothing saved yet. Record a passage and it will appear here.',
  'misc.recitations.practiceTitle': 'Practice recording',
  'misc.recitations.live': 'Live',
  'misc.recitations.heroBody':
      'Record your own recitation for private playback. Audio is never uploaded to the AI companion and is not used as Qur’anic source text.',
  'misc.recitations.stopSave': 'Stop & save',
  'misc.recitations.start': 'Start recording',
  'misc.recitations.mobileOnly': 'Recording is available in the mobile apps only.',
  'misc.recitations.privateRecording': 'Private recording',
  'misc.recitations.savedAt': 'Saved {date}',
  'misc.recitations.play': 'Play',
  'misc.recitations.delete': 'Delete',
  'misc.recitations.deleteTitle': 'Delete recording?',
  'misc.recitations.deleteBody': 'This cannot be undone.',
};

const Map<String, String> miscStringsUr = <String, String>{
  // Bottom navigation.
  'misc.nav.home': 'ہوم',
  'misc.nav.read': 'پڑھیں',
  'misc.nav.tajweed': 'تجوید',
  'misc.nav.hifz': 'حفظ',
  'misc.nav.ai': 'AI',
  'misc.nav.settings': 'ترتیبات',

  // Study companion.
  'misc.companion.title': 'مطالعہ ساتھی',
  'misc.companion.introTitle': 'آپ کی پیش رفت کے مطابق منصوبہ',
  'misc.companion.introBody': 'منصوبہ بندی، رفتار اور تجوید کی مشق — مذہبی احکام ہرگز نہیں۔',
  'misc.companion.askPlan': 'مطالعہ کا منصوبہ طلب کریں',
  'misc.companion.hint': 'مثلاً 20 منٹ میں میری باقی آیات کی دہرائی میں مدد کریں',
  'misc.companion.generate': 'روزانہ کا منصوبہ بنائیں',
  'misc.companion.generating': 'بنایا جا رہا ہے…',
  'misc.companion.fallback': 'متبادل: {reason}',
  'misc.companion.recentPlans': 'حالیہ منصوبے',
  'misc.companion.cachedOffline': 'آف لائن استعمال کے لیے محفوظ',
  'misc.companion.noPlans':
      'ابھی کوئی منصوبہ نہیں بنا۔ آپ کے منصوبے آف لائن استعمال کے لیے محفوظ رہتے ہیں۔',
  'misc.companion.steps': 'مراحل',
  'misc.companion.minutes': 'منٹ',
  'misc.companion.surahFallback': 'سورۃ {number}',
  'misc.companion.revisionTip': 'دہرائی کی تجویز',
  'misc.companion.suggestedRanges': 'تجویز کردہ تلاوت کی حدیں',
  'misc.companion.datasetNote':
      'معاون قرآنی متن نہیں لکھ سکتا۔ تمام آیات اور آڈیو شامل شدہ تصدیق شدہ ڈیٹاسیٹ اور CDN سے آتے ہیں۔',
  'misc.companion.source.llm': 'LLM',
  'misc.companion.source.local': 'مقامی',

  // Recitations.
  'misc.recitations.title': 'میری تلاوتیں',
  'misc.recitations.refresh': 'تازہ کریں',
  'misc.recitations.storageTitle': 'میڈیا اسٹوریج کنفیگر نہیں',
  'misc.recitations.storageBody':
      '.env میں SUPABASE_URL اور Supabase کی پبلش ایبل کلید شامل کریں، پھر ایپ دوبارہ چلائیں۔',
  'misc.recitations.savedTitle': 'محفوظ شدہ ریکارڈنگز',
  'misc.recitations.savedSubtitle': 'صرف آپ کے اکاؤنٹ کے لیے · AI ساتھی کو کبھی نہیں بھیجی جاتیں',
  'misc.recitations.empty': 'ابھی کچھ محفوظ نہیں۔ کوئی حصہ ریکارڈ کریں اور یہ یہاں آ جائے گا۔',
  'misc.recitations.practiceTitle': 'مشق کی ریکارڈنگ',
  'misc.recitations.live': 'لائیو',
  'misc.recitations.heroBody':
      'نجی سننے کے لیے اپنی تلاوت ریکارڈ کریں۔ آڈیو کبھی AI ساتھی پر اپ لوڈ نہیں ہوتی اور قرآنی متن کے ماخذ کے طور پر استعمال نہیں ہوتی۔',
  'misc.recitations.stopSave': 'روکیں اور محفوظ کریں',
  'misc.recitations.start': 'ریکارڈنگ شروع کریں',
  'misc.recitations.mobileOnly': 'ریکارڈنگ صرف موبائل ایپس میں دستیاب ہے۔',
  'misc.recitations.privateRecording': 'نجی ریکارڈنگ',
  'misc.recitations.savedAt': 'محفوظ کیا گیا: {date}',
  'misc.recitations.play': 'چلائیں',
  'misc.recitations.delete': 'حذف کریں',
  'misc.recitations.deleteTitle': 'ریکارڈنگ حذف کریں؟',
  'misc.recitations.deleteBody': 'یہ واپس نہیں ہو سکتا۔',
};

/// Lookup for strings owned by this file.
///
/// Falls back to [NoorStrings.t] so shared keys (for example
/// `common.cancel`) keep working from the same call site.
extension MiscStringsX on NoorStrings {
  String misc(String key) {
    return t(key);
  }
}
