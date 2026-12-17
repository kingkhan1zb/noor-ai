import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App-wide accessibility preferences: text scale and high contrast.
///
/// Stored locally under `noor_accessibility_*`, so no synced setting or
/// existing key is touched. [NoorApp] applies both values around the app.
class AccessibilityController extends ChangeNotifier {
  AccessibilityController() {
    _ready = _load();
  }

  late final Future<void> _ready;

  /// Completes when the stored values have been read (used by tests).
  Future<void> get ready => _ready;

  static const String textScaleKey = 'noor_accessibility_text_scale';
  static const String highContrastKey = 'noor_accessibility_high_contrast';
  static const double minScale = 1.0;
  static const double maxScale = 1.6;

  double _textScale = 1.0;
  bool _highContrast = false;

  double get textScale => _textScale;
  bool get highContrast => _highContrast;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _textScale = (prefs.getDouble(textScaleKey) ?? 1.0).clamp(minScale, maxScale).toDouble();
      _highContrast = prefs.getBool(highContrastKey) ?? false;
      notifyListeners();
    } catch (_) {
      // Defaults apply when storage is unavailable.
    }
  }

  Future<void> setTextScale(double value) async {
    final next = value.clamp(minScale, maxScale).toDouble();
    if (next == _textScale) return;
    _textScale = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(textScaleKey, next);
    } catch (_) {
      // The choice still applies for this session.
    }
  }

  Future<void> setHighContrast(bool value) async {
    if (value == _highContrast) return;
    _highContrast = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(highContrastKey, value);
    } catch (_) {
      // The choice still applies for this session.
    }
  }
}
