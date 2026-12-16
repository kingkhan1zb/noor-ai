import 'package:flutter/foundation.dart';

import '../core/l10n/noor_l10n.dart';
import '../data/sources/preferences_store.dart';

/// UI language selection (English or Urdu), persisted in SharedPreferences.
class LocaleController extends ChangeNotifier {
  LocaleController(this._preferences)
      : _language = AppLanguage.fromCode(_preferences.languageCode);

  final PreferencesStore _preferences;
  AppLanguage _language;

  AppLanguage get language => _language;

  Future<void> setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    await _preferences.setLanguageCode(language.code);
  }
}
