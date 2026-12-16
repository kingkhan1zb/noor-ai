import 'package:flutter/foundation.dart';

import '../data/models/user_models.dart';
import '../domain/repositories/study_repository.dart';

class SettingsController extends ChangeNotifier {
  SettingsController(this._repository);

  final StudyRepository _repository;

  AppSettings _settings = const AppSettings();
  String? _message;

  AppSettings get settings => _settings;
  String? get message => _message;
  double get fontSize => _settings.fontSize;
  String get readerTheme => _settings.readerTheme;
  String get themeMode => _settings.themeMode;
  String get translationEdition => _settings.translationEdition;
  bool get wordByWord => _settings.wordByWord;
  List<int> get revisionIntervals => List.unmodifiable(_settings.revisionIntervalDays);
  int get dailyReadingGoal => _settings.dailyReadingGoal;
  int get khatmTargetDays => _settings.khatmTargetDays;

  void sync() {
    _settings = _repository.settings;
    notifyListeners();
  }

  Future<void> setFontSize(double size) async {
    _settings = _settings.copyWith(fontSize: size.clamp(18.0, 44.0).toDouble());
    notifyListeners();
    await _persist();
  }

  Future<void> setReaderTheme(String theme) async {
    _settings = _settings.copyWith(readerTheme: theme);
    notifyListeners();
    await _persist();
  }

  Future<void> setThemeMode(String mode) async {
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _persist();
  }

  /// Selects the translation edition shown under each ayah.
  Future<void> setTranslationEdition(String editionId) async {
    if (editionId == _settings.translationEdition) return;
    _settings = _settings.copyWith(translationEdition: editionId);
    notifyListeners();
    await _persist();
  }

  /// Turns tappable word-by-word meanings on or off.
  Future<void> setWordByWord(bool enabled) async {
    if (enabled == _settings.wordByWord) return;
    _settings = _settings.copyWith(wordByWord: enabled);
    notifyListeners();
    await _persist();
  }

  Future<void> setRevisionIntervals(List<int> days) async {
    _settings = _settings.copyWith(revisionIntervalDays: days.where((d) => d > 0).toList());
    notifyListeners();
    await _persist();
  }

  Future<void> setDisplayName(String name) async {
    _settings = _settings.copyWith(displayName: name.trim().isEmpty ? 'Reader' : name.trim());
    notifyListeners();
    await _persist();
  }

  /// Sets the daily verse goal (1..100).
  Future<void> setDailyReadingGoal(int verses) async {
    _settings = _settings.copyWith(dailyReadingGoal: verses.clamp(1, 100));
    notifyListeners();
    await _persist();
  }

  /// Sets the Khatm target in days (1..365).
  Future<void> setKhatmTargetDays(int days) async {
    _settings = _settings.copyWith(khatmTargetDays: days.clamp(1, 365));
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    try {
      await _repository.updateSettings(_settings);
    } on Object catch (error) {
      _message = 'Settings will retry when the data connection returns: $error';
      notifyListeners();
    }
  }
}
