import 'noor_l10n.dart';

/// UI strings owned by the AI companion screen (chat history and voice input).
///
/// Kept in this file so the companion can be localised without touching the
/// shared [NoorStrings] table. English and Urdu are provided; other languages
/// fall back to English.
const Map<String, String> companionStringsEn = <String, String>{
  // Chat history.
  'companion.history.title': 'Chat history',
  'companion.history.empty': 'No saved conversations yet.',
  'companion.history.new': 'New conversation',
  'companion.history.untitled': 'Untitled conversation',
  'companion.history.messages': '{count} messages',
  'companion.history.delete': 'Delete',
  'companion.history.deleteTitle': 'Delete conversation?',
  'companion.history.deleteBody': 'This conversation will be removed from this device.',

  // Transcript.
  'companion.role.you': 'You',
  'companion.role.noor': 'Noor',

  // Voice input.
  'companion.voice.start': 'Record voice input',
  'companion.voice.stop': 'Stop recording',
  'companion.voice.recording': 'Recording',
  'companion.voice.transcribing': 'Transcribing…',
  'companion.voice.empty': 'Nothing was heard. Try again.',
  'companion.voice.notConfigured':
      'Voice input is not configured. Add a Groq API key to .env.',
  'companion.voice.permission': 'Microphone permission was not granted.',
  'companion.voice.unsupported': 'Voice input is available in the mobile apps only.',
  'companion.voice.failed': 'Could not transcribe: {reason}',
  'companion.voice.network':
      'Transcription failed. Check your connection and try again.',

  // Shared.
  'companion.dismiss': 'Dismiss',
};

const Map<String, String> companionStringsUr = <String, String>{
  // Chat history.
  'companion.history.title': 'گفتگو کی تاریخ',
  'companion.history.empty': 'ابھی کوئی گفتگو محفوظ نہیں۔',
  'companion.history.new': 'نئی گفتگو',
  'companion.history.untitled': 'بے عنوان گفتگو',
  'companion.history.messages': '{count} پیغامات',
  'companion.history.delete': 'حذف کریں',
  'companion.history.deleteTitle': 'گفتگو حذف کریں؟',
  'companion.history.deleteBody': 'یہ گفتگو اس ڈیوائس سے ہٹ جائے گی۔',

  // Transcript.
  'companion.role.you': 'آپ',
  'companion.role.noor': 'نور',

  // Voice input.
  'companion.voice.start': 'آواز ریکارڈ کریں',
  'companion.voice.stop': 'ریکارڈنگ روکیں',
  'companion.voice.recording': 'ریکارڈ ہو رہا ہے',
  'companion.voice.transcribing': 'نقل کی جا رہی ہے…',
  'companion.voice.empty': 'کچھ سنائی نہیں دیا۔ دوبارہ کوشش کریں۔',
  'companion.voice.notConfigured':
      'آواز کی سہولت کنفیگر نہیں۔ .env میں Groq API کلید شامل کریں۔',
  'companion.voice.permission': 'مائیکروفون کی اجازت نہیں ملی۔',
  'companion.voice.unsupported': 'آواز صرف موبائل ایپس میں دستیاب ہے۔',
  'companion.voice.failed': 'نقل نہیں ہو سکی: {reason}',
  'companion.voice.network': 'نقل ناکام رہی۔ اپنا کنکشن چیک کریں اور دوبارہ کوشش کریں۔',

  // Shared.
  'companion.dismiss': 'بند کریں',
};

/// Lookup for strings owned by [companionStringsEn] and [companionStringsUr].
///
/// Falls back to [NoorStrings.t] so shared keys keep working from the same
/// call site.
extension CompanionStringsX on NoorStrings {
  String companion(String key) {
    final table = language == AppLanguage.urdu ? companionStringsUr : companionStringsEn;
    return table[key] ?? companionStringsEn[key] ?? t(key);
  }
}
