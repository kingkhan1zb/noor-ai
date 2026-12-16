import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Display preferences that live outside the synced study settings:
/// AMOLED black surfaces and an accent seed for dynamic colour.
///
/// Stored locally in [SharedPreferences] so the choice survives a cold start
/// before any backend session is ready.
class DisplayController extends ChangeNotifier {
  DisplayController([this._preferences]) {
    _load();
  }

  static const String amoledKey = 'noor_display_amoled';
  static const String dynamicColorKey = 'noor_display_dynamic_color';
  static const String seedKey = 'noor_display_seed';

  /// Noor emerald, used until the reader picks another accent.
  static const int defaultSeed = 0xFF0F6B54;

  SharedPreferences? _preferences;
  bool _disposed = false;
  bool _amoledDark = false;
  bool _dynamicColor = false;
  int _seedValue = defaultSeed;

  /// Pure black surfaces while the dark theme is active.
  bool get amoledDark => _amoledDark;

  /// Whether the stored accent seed tints the theme (Material You style).
  bool get dynamicColor => _dynamicColor;

  /// The accent seed as an ARGB int, ready to persist.
  int get seedValue => _seedValue;

  Color get seed => Color(_seedValue);

  Future<void> _load() async {
    try {
      final preferences = _preferences ?? await SharedPreferences.getInstance();
      _preferences = preferences;
      _amoledDark = preferences.getBool(amoledKey) ?? false;
      _dynamicColor = preferences.getBool(dynamicColorKey) ?? false;
      _seedValue = preferences.getInt(seedKey) ?? defaultSeed;
      _notify();
    } on Object {
      // Local storage unavailable: keep the defaults.
    }
  }

  Future<void> setAmoledDark(bool value) async {
    if (value == _amoledDark) return;
    _amoledDark = value;
    _notify();
    await _persist((preferences) async => preferences.setBool(amoledKey, value));
  }

  Future<void> setDynamicColor(bool value) async {
    if (value == _dynamicColor) return;
    _dynamicColor = value;
    _notify();
    await _persist((preferences) async => preferences.setBool(dynamicColorKey, value));
  }

  Future<void> setSeed(Color color) async {
    final value = color.toARGB32();
    if (value == _seedValue) return;
    _seedValue = value;
    _notify();
    await _persist((preferences) async => preferences.setInt(seedKey, value));
  }

  Future<void> _persist(Future<void> Function(SharedPreferences preferences) write) async {
    try {
      final preferences = _preferences ?? await SharedPreferences.getInstance();
      _preferences = preferences;
      await write(preferences);
    } on Object {
      // Best effort: the choice still applies for this session.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
