import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../home_screen.dart';

/// App-wide, persisted "Kids mode" flag.
///
/// Kids mode is a display preference, not an identity: it never changes or
/// deletes study data, so turning it off restores the full interface exactly
/// as it was. The value is stored under `noor_kids_mode` in SharedPreferences.
class KidsModeController extends ChangeNotifier {
  KidsModeController._();

  static final KidsModeController instance = KidsModeController._();

  static const String storageKey = 'noor_kids_mode';

  bool _enabled = false;
  bool _loaded = false;
  bool _changedSinceLoad = false;

  bool get enabled => _enabled;
  bool get loaded => _loaded;

  /// Reads the saved value once. Safe to call from several widgets: later
  /// calls return immediately, and a value the user just changed is not
  /// overwritten by a slow read.
  Future<void> load() async {
    if (_loaded) return;
    bool saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getBool(storageKey) ?? false;
    } on Object {
      saved = false;
    }
    _loaded = true;
    if (!_changedSinceLoad && saved != _enabled) {
      _enabled = saved;
      notifyListeners();
    }
  }

  /// Applies the mode immediately and persists it best-effort.
  Future<void> setEnabled(bool value) async {
    _loaded = true;
    _changedSinceLoad = true;
    if (_enabled != value) {
      _enabled = value;
      notifyListeners();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(storageKey, value);
    } on Object {
      // Persisting is best-effort: the choice still applies to this session.
    }
  }

  Future<void> toggle() => setEnabled(!_enabled);
}

/// Compact "Kids mode" chip with an exit action, shown above the shell's
/// bottom navigation while Kids mode is on.
class KidsModeChip extends StatelessWidget {
  const KidsModeChip({super.key, required this.onExit});

  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 3, 3, 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        border: Border.all(color: noor.gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.child_care_rounded, size: 18, color: noor.goldInk),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              strings.profile('kids.badge'),
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: noor.goldInk,
              ),
            ),
          ),
          IconButton(
            onPressed: onExit,
            tooltip: strings.profile('kids.exit'),
            icon: const Icon(Icons.close_rounded, size: 18),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          ),
        ],
      ),
    );
  }
}

/// Home tab while Kids mode is on.
///
/// The home content is already age-appropriate, so this wrapper keeps
/// [HomeScreen] intact and only rounds the kid-facing surfaces a little more.
/// The shell handles the simplified navigation, larger text and exit chip.
class KidsHomeScreen extends StatelessWidget {
  const KidsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        cardTheme: theme.cardTheme.copyWith(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NoorRadii.large),
          ),
        ),
        chipTheme: theme.chipTheme.copyWith(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
      ),
      child: const HomeScreen(),
    );
  }
}
