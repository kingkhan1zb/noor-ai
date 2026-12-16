import 'noor_l10n.dart';

/// UI strings owned by the Settings screen.
///
/// Kept separate from [NoorStrings] so the settings surface can be localised
/// without editing the shared table. Look them up with [SettingsStringsX].
const Map<String, String> settingsStringsEn = <String, String>{
  'settings.title': 'Settings',
  'settings.subtitle': 'Personalise how Noor looks and reads',

  // Appearance.
  'settings.appearance': 'Appearance',
  'settings.appearanceSubtitle': 'Theme, colour and the reader experience.',
  'settings.theme': 'Theme',
  'settings.theme.system': 'System',
  'settings.theme.light': 'Light',
  'settings.theme.dark': 'Dark',
  'settings.amoled': 'AMOLED black',
  'settings.amoledBody': 'Pure black surfaces when the dark theme is active.',
  'settings.dynamic': 'Dynamic colour (beta)',
  'settings.dynamicBody': 'Tint Noor with an accent colour you choose.',
  'settings.seed': 'Accent colour',

  // Language.
  'settings.language': 'Language',
  'settings.languageSubtitle': 'Interface language. Qur’an text stays in Arabic.',

  // Reading.
  'settings.reading': 'Reading',
  'settings.readingSubtitle': 'Arabic text size and the reader page.',
  'settings.fontSize': 'Arabic text size',
  'settings.readerTheme': 'Reader page',
  'settings.readerDay': 'Day',
  'settings.readerNight': 'Night',

  // Qur'an translation.
  'settings.quranTranslation': 'Qur’an translation',
  'settings.quranTranslationSubtitle':
      'The language and edition shown under each ayah in the reader.',
  'settings.translationLanguage': 'Translation language',
  'settings.translationEdition': 'Edition',

  // Reminders.
  'settings.reminders': 'Reminders',
  'settings.remindersSubtitle': 'Daily revision reminders are managed in your profile.',

  // Links.
  'settings.profile': 'Profile & account',
  'settings.profileSubtitle': 'Name, password, data export and sign out.',
  'settings.about': 'About Noor AI',
  'settings.aboutSubtitle': 'Version, credits and the sources we use.',
  'settings.privacy': 'Privacy',
  'settings.privacySubtitle': 'How your reading and study data is kept.',
};

const Map<String, String> settingsStringsUr = <String, String>{
  'settings.title': 'ترتیبات',
  'settings.subtitle': 'Noor کی ظاہری شکل اور مطالعہ اپنی پسند کے مطابق بنائیں',

  // Appearance.
  'settings.appearance': 'ظاہری شکل',
  'settings.appearanceSubtitle': 'تھیم، رنگ اور پڑھنے کا تجربہ۔',
  'settings.theme': 'تھیم',
  'settings.theme.system': 'سسٹم',
  'settings.theme.light': 'روشن',
  'settings.theme.dark': 'تاریک',
  'settings.amoled': 'AMOLED سیاہ',
  'settings.amoledBody': 'تاریک تھیم میں خالص سیاہ پس منظر۔',
  'settings.dynamic': 'متحرک رنگ (بیٹا)',
  'settings.dynamicBody': 'Noor کو اپنے منتخب رنگ میں رنگ دیں۔',
  'settings.seed': 'نمایاں رنگ',

  // Language.
  'settings.language': 'زبان',
  'settings.languageSubtitle': 'انٹرفیس کی زبان۔ قرآن کا متن عربی میں ہی رہے گا۔',

  // Reading.
  'settings.reading': 'مطالعہ',
  'settings.readingSubtitle': 'عربی متن کا سائز اور صفحے کا رنگ۔',
  'settings.fontSize': 'عربی متن کا سائز',
  'settings.readerTheme': 'صفحے کا رنگ',
  'settings.readerDay': 'دن',
  'settings.readerNight': 'رات',

  // Qur'an translation.
  'settings.quranTranslation': 'قرآن کا ترجمہ',
  'settings.quranTranslationSubtitle':
      'وہ زبان اور نسخہ جو قاری میں ہر آیت کے نیچے دکھایا جاتا ہے۔',
  'settings.translationLanguage': 'ترجمے کی زبان',
  'settings.translationEdition': 'نسخہ',

  // Reminders.
  'settings.reminders': 'یاد دہانیاں',
  'settings.remindersSubtitle': 'روزانہ دہرائی کی یاد دہانیاں آپ کے پروفائل سے سنبھالی جاتی ہیں۔',

  // Links.
  'settings.profile': 'پروفائل اور اکاؤنٹ',
  'settings.profileSubtitle': 'نام، پاس ورڈ، ڈیٹا ایکسپورٹ اور سائن آؤٹ۔',
  'settings.about': 'Noor AI کے بارے میں',
  'settings.aboutSubtitle': 'ورژن، کریڈٹس اور ہمارے ماخذ۔',
  'settings.privacy': 'رازداری',
  'settings.privacySubtitle': 'آپ کا مطالعہ اور ڈیٹا کیسے محفوظ رہتا ہے۔',
};

/// Lookup for strings owned by this file, falling back to English.
extension SettingsStringsX on NoorStrings {
  String settings(String key) {
    final table = language == AppLanguage.urdu ? settingsStringsUr : settingsStringsEn;
    return table[key] ?? settingsStringsEn[key] ?? key;
  }
}
