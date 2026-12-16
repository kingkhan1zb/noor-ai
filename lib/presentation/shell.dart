import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import '../core/l10n/misc_strings.dart';
import '../core/l10n/noor_l10n.dart';
import '../core/l10n/profile_strings.dart';
import '../core/l10n/worship_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/noor_icons.dart';
import '../core/theme/noor_motion.dart';
import 'screens/ai/companion_screen.dart';
import 'screens/hifz/hifz_screen.dart';
import 'screens/home_screen.dart';
import 'screens/kids/kids_home_screen.dart';
import 'screens/library/tafsir_screen.dart';
import 'screens/reading/reader_screen.dart';
import 'screens/reading/surah_list_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/tajweed/tajweed_screen.dart';
import 'screens/worship/tasbih_screen.dart';
import 'screens/worship/worship_screen.dart';
import 'widgets/noor_ornaments.dart';

/// Wide layouts switch from the bottom bar to a NavigationRail-style side bar.
const double _railBreakpoint = 720;

/// Fullest rail with labels.
const double _extendedRailBreakpoint = 1024;

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final KidsModeController _kids = KidsModeController.instance;
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _kids.addListener(_onKidsModeChanged);
    _kids.load();
    _listenForLinks();
  }

  @override
  void dispose() {
    unawaited(_linkSubscription?.cancel());
    _kids.removeListener(_onKidsModeChanged);
    super.dispose();
  }

  void _onKidsModeChanged() {
    if (!mounted) return;
    setState(() {
      // Kids mode only keeps Home, Read and Tajweed: move off any hidden tab.
      if (_kids.enabled && _index > 2) _index = 0;
    });
  }

  /// Launcher shortcuts and the Quick Settings tile arrive as
  /// `noorai://shortcut/<action>`; shared verses and the home-screen widget
  /// arrive as `noorai://surah/<surah>[/<ayah>]` or
  /// `noorai://tafsir/<surah>/<ayah>`. Auth callbacks
  /// (`noorai://auth-callback`) belong to the auth flow and are ignored here.
  void _listenForLinks() {
    try {
      _linkSubscription = _appLinks.uriLinkStream.listen(_handleLink, onError: (Object _) {});
    } on Object {
      // Deep links are a mobile/web extra; unsupported platforms simply skip.
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _readInitialLink());
  }

  Future<void> _readInitialLink() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null && mounted) _handleLink(initial);
    } on Object {
      // No link support on this platform.
    }
  }

  void _handleLink(Uri uri) {
    if (!mounted || uri.scheme != 'noorai') return;
    if (uri.host == 'auth-callback') return;
    if (uri.host == 'surah' || uri.host == 'tafsir') {
      _openVerseLink(uri);
      return;
    }
    if (uri.host != 'shortcut') return;
    final action = uri.pathSegments.isEmpty ? '' : uri.pathSegments.first;
    if (action == 'read') {
      _select(1);
    } else if (action == 'prayer') {
      _select(4);
    } else if (action == 'tasbih') {
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const TasbihScreen()),
      );
    }
  }

  /// Opens a shared verse: `noorai://surah/<surah>[/<ayah>]` in the reader or
  /// `noorai://tafsir/<surah>/<ayah>` in the tafsir screen.
  void _openVerseLink(Uri uri) {
    final segments = uri.pathSegments;
    if (segments.isEmpty) return;
    final surah = int.tryParse(segments.first);
    if (surah == null || surah < 1 || surah > 114) return;
    final parsedAyah = segments.length > 1 ? int.tryParse(segments[1]) : null;
    final ayah = parsedAyah != null && parsedAyah > 0 ? parsedAyah : null;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    if (uri.host == 'tafsir') {
      if (ayah == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TafsirScreen(surahNumber: surah, verseNumber: ayah),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(surahNumber: surah, initialVerse: ayah),
      ),
    );
  }

  void _select(int index) {
    if (_kids.enabled && index > 2) index = 0;
    if (index == _index) return;
    setState(() => _index = index);
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  List<_NoorDestination> _destinations(BuildContext context, bool kids) {
    final strings = context.strings;
    return <_NoorDestination>[
      _NoorDestination(
        index: 0,
        icon: const _NavGlyph(glyph: NoorGlyph.crescent, ornament: NoorGlyph.lantern),
        label: strings.misc('misc.nav.home'),
      ),
      _NoorDestination(
        index: 1,
        icon: const NoorIcon(NoorGlyph.rehal, size: 23),
        label: strings.misc('misc.nav.read'),
      ),
      _NoorDestination(
        index: 2,
        icon: const NoorIcon(NoorGlyph.tajweed, size: 23),
        label: strings.misc('misc.nav.tajweed'),
      ),
      if (!kids) ...<_NoorDestination>[
        _NoorDestination(
          index: 3,
          icon: const NoorIcon(NoorGlyph.hifz, size: 23),
          label: strings.misc('misc.nav.hifz'),
        ),
        _NoorDestination(
          index: 4,
          icon: const NoorIcon(NoorGlyph.dome, size: 23),
          label: context.worship('worship.nav.tab'),
        ),
        _NoorDestination(
          index: 5,
          icon: const NoorIcon(NoorGlyph.noor, size: 23),
          label: strings.misc('misc.nav.ai'),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final kids = _kids.enabled;
    final destinations = _destinations(context, kids);
    // The six tabs stay mounted so toggling Kids mode never loses scroll or
    // form state; Kids mode only hides destinations and clamps the index.
    final stack = IndexedStack(
      index: _index,
      children: <Widget>[
        kids ? const KidsHomeScreen() : const HomeScreen(),
        const SurahListScreen(),
        const TajweedScreen(),
        const HifzScreen(),
        const WorshipScreen(),
        const CompanionScreen(),
      ],
    );
    final scaffold = LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _railBreakpoint;
        if (wide) {
          return Scaffold(
            body: SafeArea(
              bottom: false,
              child: Row(
                children: <Widget>[
                  _NoorRail(
                    destinations: destinations,
                    selectedIndex: _index,
                    extended: constraints.maxWidth >= _extendedRailBreakpoint,
                    kids: kids,
                    onSelected: _select,
                    onSettings: _openSettings,
                    onExitKids: () => _kids.setEnabled(false),
                  ),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      left: false,
                      right: false,
                      child: stack,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          body: SafeArea(bottom: false, child: stack),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (kids) ...<Widget>[
                    KidsModeChip(onExit: () => _kids.setEnabled(false)),
                    const SizedBox(height: 8),
                  ],
                  _NoorBottomBar(
                    destinations: destinations,
                    selectedIndex: _index,
                    onSelected: _select,
                    onSettings: _openSettings,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (!kids) return scaffold;
    // Raise the text-size floor for young readers without capping the
    // accessibility setting someone may have chosen above it.
    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1.12,
      child: scaffold,
    );
  }
}

/// One shell destination: the stack index it shows, its glyph and its label.
class _NoorDestination {
  const _NoorDestination({required this.index, required this.icon, required this.label});

  final int index;
  final Widget icon;
  final String label;
}

/// The floating Noor bar: a soft elevated pill with a gold hairline, an
/// animated indicator and a compact settings action.
class _NoorBottomBar extends StatelessWidget {
  const _NoorBottomBar({
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSettings,
  });

  final List<_NoorDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            theme.colorScheme.surface,
            Color.alphaBlend(
              noor.gold.withValues(alpha: noor.isDark ? 0.05 : 0.03),
              theme.colorScheme.surface,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: noor.gold.withValues(alpha: 0.24)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: noor.isDark ? 0.42 : 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: Stack(
          children: <Widget>[
            // Gold hairline accent along the top edge.
            Positioned(
              top: 0,
              left: 28,
              right: 28,
              child: Container(
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      noor.gold.withValues(alpha: 0),
                      noor.gold.withValues(alpha: 0.55),
                      noor.gold.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 6, 6),
              child: Material(
                type: MaterialType.transparency,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth = constraints.maxWidth / destinations.length;
                          // Icon-only below ~58dp per item; labels only when the
                          // bar is wide enough and text has not been scaled up.
                          final showLabels = itemWidth >= 58 &&
                              MediaQuery.textScalerOf(context).scale(12) <= 15;
                          return Row(
                            children: <Widget>[
                              for (final destination in destinations)
                                Expanded(
                                  child: _NoorNavItem(
                                    destination: destination,
                                    selected: destination.index == selectedIndex,
                                    showLabel: showLabels,
                                    onTap: () => onSelected(destination.index),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      color: noor.gold.withValues(alpha: 0.22),
                    ),
                    _SettingsButton(onTap: onSettings),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoorNavItem extends StatelessWidget {
  const _NoorNavItem({
    required this.destination,
    required this.selected,
    required this.showLabel,
    required this.onTap,
  });

  final _NoorDestination destination;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final reduce = noorReduceMotion(context);
    final active = selected
        ? (noor.isDark ? noor.gold : NoorColors.emeraldDeep)
        : theme.colorScheme.onSurfaceVariant;
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 240);
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 30,
        containedInkWell: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _NavIconBubble(icon: destination.icon, selected: selected, color: active, duration: duration),
              if (showLabel) ...<Widget>[
                const SizedBox(height: 3),
                AnimatedOpacity(
                  opacity: selected ? 1 : 0.82,
                  duration: duration,
                  child: Text(
                    destination.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: NoorFonts.body,
                      fontSize: 10.5,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: active,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The animated gold pill behind a selected glyph.
class _NavIconBubble extends StatelessWidget {
  const _NavIconBubble({
    required this.icon,
    required this.selected,
    required this.color,
    required this.duration,
  });

  final Widget icon;
  final bool selected;
  final Color color;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      width: 36,
      height: 28,
      decoration: BoxDecoration(
        color: selected ? noor.gold.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: selected ? noor.gold.withValues(alpha: 0.4) : Colors.transparent,
          width: 0.8,
        ),
      ),
      child: Center(
        child: AnimatedScale(
          scale: selected ? 1.06 : 1,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: IconTheme(
            data: IconThemeData(color: color, size: 22),
            child: icon,
          ),
        ),
      ),
    );
  }
}

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final label = context.strings.misc('misc.nav.settings');
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noor.gold.withValues(alpha: 0.1),
              border: Border.all(color: noor.gold.withValues(alpha: 0.28), width: 0.8),
            ),
            child: Icon(
              Icons.settings_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Side navigation for tablets and landscape: the same destinations plus
/// settings, stacked vertically with an optional label column.
class _NoorRail extends StatelessWidget {
  const _NoorRail({
    required this.destinations,
    required this.selectedIndex,
    required this.extended,
    required this.kids,
    required this.onSelected,
    required this.onSettings,
    required this.onExitKids,
  });

  final List<_NoorDestination> destinations;
  final int selectedIndex;
  final bool extended;
  final bool kids;
  final ValueChanged<int> onSelected;
  final VoidCallback onSettings;
  final VoidCallback onExitKids;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    return Container(
      width: extended ? 208 : 88,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: <Color>[
            theme.colorScheme.surface,
            theme.colorScheme.surfaceContainerLow,
          ],
        ),
        border: BorderDirectional(
          end: BorderSide(color: noor.gold.withValues(alpha: 0.22)),
        ),
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 16, 12, 10),
              child: extended
                  ? Row(
                      children: <Widget>[
                        const NoorLogoMark(size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Noor AI',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontFamily: NoorFonts.heading,
                            ),
                          ),
                        ),
                      ],
                    )
                  : const Center(child: NoorLogoMark(size: 32)),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Column(
                  children: <Widget>[
                    for (final destination in destinations)
                      _NoorRailItem(
                        destination: destination,
                        selected: destination.index == selectedIndex,
                        extended: extended,
                        onTap: () => onSelected(destination.index),
                      ),
                  ],
                ),
              ),
            ),
            if (kids) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: Tooltip(
                  message: strings.profile('kids.exit'),
                  child: InkResponse(
                    onTap: onExitKids,
                    radius: 22,
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.8),
                        border: Border.all(color: noor.gold.withValues(alpha: 0.4)),
                      ),
                      child: Icon(Icons.child_care_rounded, color: noor.goldInk),
                    ),
                  ),
                ),
              ),
            ],
            const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.all(8),
              child: extended
                  ? ListTile(
                      leading: Icon(
                        Icons.settings_outlined,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(strings.misc('misc.nav.settings')),
                      onTap: onSettings,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(NoorRadii.small),
                      ),
                    )
                  : IconButton(
                      tooltip: strings.misc('misc.nav.settings'),
                      onPressed: onSettings,
                      icon: const Icon(Icons.settings_outlined),
                      style: IconButton.styleFrom(
                        backgroundColor: noor.gold.withValues(alpha: 0.1),
                        side: BorderSide(color: noor.gold.withValues(alpha: 0.28), width: 0.8),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoorRailItem extends StatelessWidget {
  const _NoorRailItem({
    required this.destination,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  final _NoorDestination destination;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final reduce = noorReduceMotion(context);
    final active = selected
        ? (noor.isDark ? noor.gold : NoorColors.emeraldDeep)
        : theme.colorScheme.onSurfaceVariant;
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 240);
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(NoorRadii.small + 2),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(extended ? 8 : 0, 5, extended ? 10 : 0, 5),
              child: Row(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment:
                    extended ? MainAxisAlignment.start : MainAxisAlignment.center,
                children: <Widget>[
                  _NavIconBubble(
                    icon: destination.icon,
                    selected: selected,
                    color: active,
                    duration: duration,
                  ),
                  if (extended) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: NoorFonts.body,
                          fontSize: 12.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                          color: active,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A crescent with a small lantern tucked into its curve.
class _NavGlyph extends StatelessWidget {
  const _NavGlyph({required this.glyph, required this.ornament});

  final NoorGlyph glyph;
  final NoorGlyph ornament;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            top: 1,
            child: NoorIcon(glyph, size: 19, strokeWidth: 1.5),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: NoorIcon(ornament, size: 11, strokeWidth: 1.7),
          ),
        ],
      ),
    );
  }
}
