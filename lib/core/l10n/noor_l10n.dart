import 'package:flutter/widgets.dart';

import 'hifz_strings.dart';
import 'home_strings.dart';
import 'learning_strings.dart';
import 'library_strings.dart';
import 'misc_strings.dart';
import 'namaz_strings.dart';
import 'azkar_strings.dart';
import 'khatm_strings.dart';
import 'qasas_strings.dart';
import 'phase3_strings.dart';
import 'phase4_strings.dart';
import 'phase5_strings.dart';
import 'content_strings.dart';
import 'companion_strings.dart';
import 'page_mode_strings.dart';
import 'profile_strings.dart';
import 'reading_strings.dart';
import 'settings_strings.dart';
import 'strings_ar.dart';
import 'strings_bn.dart';
import 'strings_fa.dart';
import 'strings_hi.dart';
import 'strings_id.dart';
import 'strings_ms.dart';
import 'strings_ps.dart';
import 'strings_tr.dart';
import 'tajweed_strings.dart';
import 'worship_strings.dart';

/// Languages the UI can be shown in. Qur'an text, translation and
/// transliteration are content and never translated by the UI layer.
enum AppLanguage {
  english('English', Locale('en')),
  urdu('اردو', Locale('ur')),
  arabic('العربية', Locale('ar')),
  hindi('हिन्दी', Locale('hi')),
  bengali('বাংলা', Locale('bn')),
  persian('فارسی', Locale('fa')),
  indonesian('Bahasa Indonesia', Locale('id')),
  malay('Bahasa Melayu', Locale('ms')),
  pashto('پښتو', Locale('ps')),
  turkish('Türkçe', Locale('tr'));

  const AppLanguage(this.nativeLabel, this.locale);

  final String nativeLabel;
  final Locale locale;

  static AppLanguage fromCode(String? code) => values.firstWhere(
        (language) => language.locale.languageCode == code,
        orElse: () => english,
      );

  String get code => locale.languageCode;
}

/// Keyed UI strings. Arabic content is never routed through here.
class NoorStrings {
  const NoorStrings(this.language);

  final AppLanguage language;

  bool get isUrdu => language == AppLanguage.urdu;
  bool get isRtl =>
      language == AppLanguage.urdu ||
      language == AppLanguage.arabic ||
      language == AppLanguage.persian ||
      language == AppLanguage.pashto;

  String t(String key) {
    final table = switch (language) {
      AppLanguage.english => _english,
      AppLanguage.urdu => _urdu,
      AppLanguage.arabic => arabicStrings,
      AppLanguage.hindi => hindiStrings,
      AppLanguage.bengali => bengaliStrings,
      AppLanguage.persian => persianStrings,
      AppLanguage.indonesian => indonesianStrings,
      AppLanguage.malay => malayStrings,
      AppLanguage.pashto => pashtoStrings,
      AppLanguage.turkish => turkishStrings,
    };
    return _featureStrings[key] ??
        _azkarStrings[key] ??
        _khatmStrings[key] ??
        _qasasStrings[key] ??
        _phase3Strings[key] ??
        _phase4Strings[key] ??
        _phase5Strings[key] ??
        table[key] ??
        _english[key] ??
        key;
  }

  /// Strings owned by newer features (for example the Namaz tracker), kept
  /// out of the large shared tables so those files stay untouched.
  Map<String, String> get _featureStrings => switch (language) {
        AppLanguage.english => namazStringsEn,
        AppLanguage.urdu => namazStringsUr,
        AppLanguage.arabic => namazStringsAr,
        AppLanguage.hindi => namazStringsHi,
        AppLanguage.bengali => namazStringsBn,
        AppLanguage.persian => namazStringsFa,
        AppLanguage.indonesian => namazStringsId,
        AppLanguage.malay => namazStringsMs,
        AppLanguage.pashto => namazStringsPs,
        AppLanguage.turkish => namazStringsTr,
      };

  /// Strings for the morning and evening Azkar.
  Map<String, String> get _azkarStrings => switch (language) {
        AppLanguage.english => azkarStringsEn,
        AppLanguage.urdu => azkarStringsUr,
        AppLanguage.arabic => azkarStringsAr,
        AppLanguage.hindi => azkarStringsHi,
        AppLanguage.bengali => azkarStringsBn,
        AppLanguage.persian => azkarStringsFa,
        AppLanguage.indonesian => azkarStringsId,
        AppLanguage.malay => azkarStringsMs,
        AppLanguage.pashto => azkarStringsPs,
        AppLanguage.turkish => azkarStringsTr,
      };

  /// Strings for Group Khatm.
  Map<String, String> get _khatmStrings => switch (language) {
        AppLanguage.english => khatmStringsEn,
        AppLanguage.urdu => khatmStringsUr,
        AppLanguage.arabic => khatmStringsAr,
        AppLanguage.hindi => khatmStringsHi,
        AppLanguage.bengali => khatmStringsBn,
        AppLanguage.persian => khatmStringsFa,
        AppLanguage.indonesian => khatmStringsId,
        AppLanguage.malay => khatmStringsMs,
        AppLanguage.pashto => khatmStringsPs,
        AppLanguage.turkish => khatmStringsTr,
      };

  /// Strings for Qasas-ul-Anbiya.
  Map<String, String> get _qasasStrings => switch (language) {
        AppLanguage.english => qasasStringsEn,
        AppLanguage.urdu => qasasStringsUr,
        AppLanguage.arabic => qasasStringsAr,
        AppLanguage.hindi => qasasStringsHi,
        AppLanguage.bengali => qasasStringsBn,
        AppLanguage.persian => qasasStringsFa,
        AppLanguage.indonesian => qasasStringsId,
        AppLanguage.malay => qasasStringsMs,
        AppLanguage.pashto => qasasStringsPs,
        AppLanguage.turkish => qasasStringsTr,
      };

  /// Strings for the Phase 3 worship features.
  Map<String, String> get _phase3Strings => switch (language) {
        AppLanguage.english => phase3StringsEn,
        AppLanguage.urdu => phase3StringsUr,
        AppLanguage.arabic => phase3StringsAr,
        AppLanguage.hindi => phase3StringsHi,
        AppLanguage.bengali => phase3StringsBn,
        AppLanguage.persian => phase3StringsFa,
        AppLanguage.indonesian => phase3StringsId,
        AppLanguage.malay => phase3StringsMs,
        AppLanguage.pashto => phase3StringsPs,
        AppLanguage.turkish => phase3StringsTr,
      };

  /// Strings for the Phase 4 learning and community features.
  Map<String, String> get _phase4Strings => switch (language) {
        AppLanguage.english => phase4StringsEn,
        AppLanguage.urdu => phase4StringsUr,
        AppLanguage.arabic => phase4StringsAr,
        AppLanguage.hindi => phase4StringsHi,
        AppLanguage.bengali => phase4StringsBn,
        AppLanguage.persian => phase4StringsFa,
        AppLanguage.indonesian => phase4StringsId,
        AppLanguage.malay => phase4StringsMs,
        AppLanguage.pashto => phase4StringsPs,
        AppLanguage.turkish => phase4StringsTr,
      };

  /// Strings for the Phase 5 platform features.
  Map<String, String> get _phase5Strings => switch (language) {
        AppLanguage.english => phase5StringsEn,
        AppLanguage.urdu => phase5StringsUr,
        AppLanguage.arabic => phase5StringsAr,
        AppLanguage.hindi => phase5StringsHi,
        AppLanguage.bengali => phase5StringsBn,
        AppLanguage.persian => phase5StringsFa,
        AppLanguage.indonesian => phase5StringsId,
        AppLanguage.malay => phase5StringsMs,
        AppLanguage.pashto => phase5StringsPs,
        AppLanguage.turkish => phase5StringsTr,
      };

  static const Map<String, String> _english = <String, String>{
    ...homeStringsEn,
    ...readingStringsEn,
    ...tajweedStringsEn,
    ...hifzStringsEn,
    ...miscStringsEn,
    ...worshipStringsEn,
    ...profileStringsEn,
    ...libraryStringsEn,
    ...learningStringsEn,
    ...pageModeStringsEn,
    ...contentStringsEn,
    ...companionStringsEn,
    ...settingsStringsEn,
    'app.tagline': 'Qur’an · Tajweed · Hifz',
    'common.cancel': 'Cancel',
    'common.close': 'Close',
    'common.update': 'Update',
    'onboarding.skip': 'Skip',
    'onboarding.next': 'Next',
    'onboarding.start': 'Get started',
    'onboarding.read.title': 'Read with presence',
    'onboarding.read.body':
        'Verified Uthmani text with Saheeh International meanings, page by page, fully offline.',
    'onboarding.tajweed.title': 'Learn Tajweed',
    'onboarding.tajweed.body': 'Colour-coded rules, short lessons and progress that sticks with you.',
    'onboarding.hifz.title': 'Memorise & revise',
    'onboarding.hifz.body':
        'Hifz plans, revision logs and an AI study companion that keeps your streak alive.',
    'auth.welcomeBack': 'Welcome back',
    'auth.createTitle': 'Create your study account',
    'auth.signInSubtitle': 'Sign in to continue your reading, revision and hifz progress.',
    'auth.signUpSubtitle': 'One account keeps your bookmarks, revisions and plans in sync.',
    'auth.signIn': 'Sign in',
    'auth.createAccount': 'Create account',
    'auth.email': 'Email',
    'auth.password': 'Password',
    'auth.confirmPassword': 'Confirm password',
    'auth.forgot': 'Forgot password?',
    'auth.continueAnonymous': 'Continue anonymously',
    'auth.resendEmail': 'Resend email',
    'auth.showPassword': 'Show password',
    'auth.hidePassword': 'Hide password',
    'auth.validEmail': 'Enter a valid email',
    'auth.minPassword': 'Use at least 6 characters',
    'auth.passwordMismatch': 'Passwords do not match',
    'auth.resetTitle': 'Reset password',
    'auth.resetBody': 'We will email you a recovery link that opens this app.',
    'auth.sendLink': 'Send link',
    'auth.demoNotice': 'No backend configured: the app runs in offline demo mode with sample data.',
    'profile.title': 'Profile & account',
    'profile.avatarSubtitle': 'Name, password, data export, sign out',
    'profile.photoTitle': 'Profile photo',
    'profile.photoSubtitle': 'Stored in your private Supabase bucket (only you can change it).',
    'profile.choosePhoto': 'Choose a photo',
    'profile.removePhoto': 'Remove photo',
    'profile.storageMissing': 'Supabase storage is not configured. Add credentials to .env.',
    'profile.studyProfile': 'Study profile',
    'profile.studyProfileSubtitle': 'How your name appears across the app.',
    'profile.displayName': 'Display name',
    'profile.saveName': 'Save name',
    'profile.security': 'Security',
    'profile.securitySubtitle': 'Password for your email account.',
    'profile.changePassword': 'Change password',
    'profile.changePasswordSubtitle': 'Set a new password for this account',
    'profile.yourData': 'Your data',
    'profile.yourDataSubtitle': 'Everything stored for this account.',
    'profile.exportData': 'Export my data',
    'profile.exportSubtitle': 'JSON backup you can copy anywhere',
    'profile.signOut': 'Sign out',
    'profile.signOutQuestion': 'Sign out?',
    'profile.signOutBody': 'Your progress stays saved to your account.',
    'profile.guestSession': 'Anonymous guest session',
    'profile.guest': 'Guest',
    'profile.syncedAccount': 'Synced account',
    'profile.demoOffline': 'Demo · offline',
    'profile.passwordUpdated': 'Password updated.',
    'profile.backupCopied': 'Backup JSON copied to clipboard.',
    'profile.exportFailed': 'Export failed',
    'profile.nothingStored': 'Nothing stored yet.',
    'profile.yourDataTitle': 'Your data',
    'profile.copyJson': 'Copy JSON',
    'profile.newPassword': 'New password',
    'profile.confirmPassword': 'Confirm password',
    'profile.language': 'Language',
    'profile.languageSubtitle': 'Interface language. Qur’an text stays in Arabic.',
    'profile.reminders': 'Revision reminders',
    'profile.remindersSubtitle': 'A daily notification for due Hifz revisions.',
    'profile.reminderTime': 'Reminder time',
    'profile.notificationsDenied': 'Notification permission was not granted.',
    'recovery.title': 'Choose a new password',
    'recovery.subtitle': 'Your recovery link signed you in. Set a new password to finish.',
    'recovery.newPassword': 'New password',
    'recovery.confirmPassword': 'Confirm new password',
    'recovery.update': 'Update password',
    'recovery.notNow': 'Not now',
    'recovery.done': 'Password updated. You are signed in.',
  };

  static const Map<String, String> _urdu = <String, String>{
    ...homeStringsUr,
    ...readingStringsUr,
    ...tajweedStringsUr,
    ...hifzStringsUr,
    ...miscStringsUr,
    ...worshipStringsUr,
    ...profileStringsUr,
    ...libraryStringsUr,
    ...learningStringsUr,
    ...pageModeStringsUr,
    ...contentStringsUr,
    ...companionStringsUr,
    ...settingsStringsUr,
    'app.tagline': 'قرآن · تجوید · حفظ',
    'common.cancel': 'منسوخ',
    'common.close': 'بند کریں',
    'common.update': 'اپ ڈیٹ',
    'onboarding.skip': 'چھوڑیں',
    'onboarding.next': 'آگے',
    'onboarding.start': 'شروع کریں',
    'onboarding.read.title': 'حضورِ قلب کے ساتھ پڑھیں',
    'onboarding.read.body':
        'تصدیق شدہ عثمانی متن، صحیح انٹرنیشنل ترجمے کے ساتھ — صفحہ بہ صفحہ، مکمل طور پر آف لائن۔',
    'onboarding.tajweed.title': 'تجوید سیکھیں',
    'onboarding.tajweed.body': 'رنگوں کے ساتھ قواعد، مختصر اسباق اور ایسی پیش رفت جو یاد رہے۔',
    'onboarding.hifz.title': 'حفظ اور دہرائی',
    'onboarding.hifz.body':
        'حفظ کے منصوبے، دہرائی کا ریکارڈ اور ایک AI ساتھی جو آپ کا تسلسل برقرار رکھے۔',
    'auth.welcomeBack': 'خوش آمدید',
    'auth.createTitle': 'اپنا مطالعہ اکاؤنٹ بنائیں',
    'auth.signInSubtitle': 'اپنی تلاوت، دہرائی اور حفظ کی پیش رفت جاری رکھنے کے لیے سائن اِن کریں۔',
    'auth.signUpSubtitle': 'ایک اکاؤنٹ آپ کے بک مارکس، دہرائی اور منصوبوں کو ہم آہنگ رکھتا ہے۔',
    'auth.signIn': 'سائن اِن',
    'auth.createAccount': 'اکاؤنٹ بنائیں',
    'auth.email': 'ای میل',
    'auth.password': 'پاس ورڈ',
    'auth.confirmPassword': 'پاس ورڈ دوبارہ لکھیں',
    'auth.forgot': 'پاس ورڈ بھول گئے؟',
    'auth.continueAnonymous': 'مہمان کے طور پر جاری رکھیں',
    'auth.resendEmail': 'دوبارہ ای میل بھیجیں',
    'auth.showPassword': 'پاس ورڈ دکھائیں',
    'auth.hidePassword': 'پاس ورڈ چھپائیں',
    'auth.validEmail': 'درست ای میل درج کریں',
    'auth.minPassword': 'کم از کم 6 حروف استعمال کریں',
    'auth.passwordMismatch': 'پاس ورڈ مختلف ہیں',
    'auth.resetTitle': 'پاس ورڈ ری سیٹ کریں',
    'auth.resetBody': 'ہم آپ کو ایک ریکوری لنک ای میل کریں گے جو یہی ایپ کھولے گا۔',
    'auth.sendLink': 'لنک بھیجیں',
    'auth.demoNotice': 'بیک اینڈ کنفیگر نہیں: ایپ نمونہ ڈیٹا کے ساتھ آف لائن ڈیمو موڈ میں چل رہی ہے۔',
    'profile.title': 'پروفائل اور اکاؤنٹ',
    'profile.avatarSubtitle': 'نام، پاس ورڈ، ڈیٹا ایکسپورٹ، سائن آؤٹ',
    'profile.photoTitle': 'پروفائل تصویر',
    'profile.photoSubtitle': 'آپ کے نجی Supabase اسٹوریج میں محفوظ (صرف آپ تبدیل کر سکتے ہیں)۔',
    'profile.choosePhoto': 'تصویر منتخب کریں',
    'profile.removePhoto': 'تصویر ہٹائیں',
    'profile.storageMissing': 'Supabase اسٹوریج کنفیگر نہیں۔ .env میں کریڈنشلز شامل کریں۔',
    'profile.studyProfile': 'مطالعہ پروفائل',
    'profile.studyProfileSubtitle': 'نام ایپ میں کہاں نظر آئے گا۔',
    'profile.displayName': 'ڈسپلے نام',
    'profile.saveName': 'نام محفوظ کریں',
    'profile.security': 'سیکیورٹی',
    'profile.securitySubtitle': 'آپ کے ای میل اکاؤنٹ کا پاس ورڈ۔',
    'profile.changePassword': 'پاس ورڈ تبدیل کریں',
    'profile.changePasswordSubtitle': 'اس اکاؤنٹ کے لیے نیا پاس ورڈ مقرر کریں',
    'profile.yourData': 'آپ کا ڈیٹا',
    'profile.yourDataSubtitle': 'اس اکاؤنٹ کے لیے محفوظ سب کچھ۔',
    'profile.exportData': 'میرا ڈیٹا ایکسپورٹ کریں',
    'profile.exportSubtitle': 'JSON بیک اپ جو کہیں بھی کاپی ہو سکے',
    'profile.signOut': 'سائن آؤٹ',
    'profile.signOutQuestion': 'سائن آؤٹ کریں؟',
    'profile.signOutBody': 'آپ کی پیش رفت آپ کے اکاؤنٹ میں محفوظ رہے گی۔',
    'profile.guestSession': 'گمنام مہمان سیشن',
    'profile.guest': 'مہمان',
    'profile.syncedAccount': 'منسلک اکاؤنٹ',
    'profile.demoOffline': 'ڈیمو · آف لائن',
    'profile.passwordUpdated': 'پاس ورڈ اپ ڈیٹ ہو گیا۔',
    'profile.backupCopied': 'بیک اپ JSON کلپ بورڈ پر کاپی ہو گیا۔',
    'profile.exportFailed': 'ایکسپورٹ ناکام',
    'profile.nothingStored': 'ابھی کچھ محفوظ نہیں۔',
    'profile.yourDataTitle': 'آپ کا ڈیٹا',
    'profile.copyJson': 'JSON کاپی کریں',
    'profile.newPassword': 'نیا پاس ورڈ',
    'profile.confirmPassword': 'پاس ورڈ دوبارہ لکھیں',
    'profile.language': 'زبان',
    'profile.languageSubtitle': 'انٹرفیس کی زبان۔ قرآن کا متن عربی میں ہی رہے گا۔',
    'profile.reminders': 'دہرائی کی یاد دہانیاں',
    'profile.remindersSubtitle': 'حفظ کی دہرائی کے لیے روزانہ اطلاع۔',
    'profile.reminderTime': 'یاد دہانی کا وقت',
    'profile.notificationsDenied': 'اطلاعات کی اجازت نہیں ملی۔',
    'recovery.title': 'نیا پاس ورڈ منتخب کریں',
    'recovery.subtitle': 'آپ کے ریکوری لنک نے سائن اِن کیا۔ مکمل کرنے کے لیے نیا پاس ورڈ مقرر کریں۔',
    'recovery.newPassword': 'نیا پاس ورڈ',
    'recovery.confirmPassword': 'نیا پاس ورڈ دوبارہ لکھیں',
    'recovery.update': 'پاس ورڈ اپ ڈیٹ کریں',
    'recovery.notNow': 'ابھی نہیں',
    'recovery.done': 'پاس ورڈ اپ ڈیٹ ہو گیا۔ آپ سائن اِن ہیں۔',
  };
}

/// Provides [NoorStrings] to the widget tree. Mounted by `NoorApp` so that
/// every route and dialog picks up the selected language.
class NoorLocalizations extends InheritedWidget {
  const NoorLocalizations({super.key, required this.strings, required super.child});

  final NoorStrings strings;

  static NoorStrings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<NoorLocalizations>();
    return scope?.strings ?? const NoorStrings(AppLanguage.english);
  }

  @override
  bool updateShouldNotify(NoorLocalizations oldWidget) =>
      oldWidget.strings.language != strings.language;
}

extension NoorL10nX on BuildContext {
  NoorStrings get strings => NoorLocalizations.of(this);
}
