import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/noor_icons.dart';
import 'screens/ai/companion_screen.dart';
import 'screens/hifz/hifz_screen.dart';
import 'screens/home_screen.dart';
import 'screens/reading/surah_list_screen.dart';
import 'screens/tajweed/tajweed_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static final _destinations = <NavigationDestination>[
    NavigationDestination(
      icon: const _NavGlyph(glyph: NoorGlyph.crescent, ornament: NoorGlyph.lantern),
      selectedIcon: const _NavGlyph(glyph: NoorGlyph.crescent, ornament: NoorGlyph.lantern),
      label: 'Home',
    ),
    NavigationDestination(
      icon: const NoorIcon(NoorGlyph.rehal, size: 25),
      selectedIcon: const NoorIcon(NoorGlyph.rehal, size: 25),
      label: 'Read',
    ),
    NavigationDestination(
      icon: const NoorIcon(NoorGlyph.tajweed, size: 25),
      selectedIcon: const NoorIcon(NoorGlyph.tajweed, size: 25),
      label: 'Tajweed',
    ),
    NavigationDestination(
      icon: const NoorIcon(NoorGlyph.hifz, size: 25),
      selectedIcon: const NoorIcon(NoorGlyph.hifz, size: 25),
      label: 'Hifz',
    ),
    NavigationDestination(
      icon: const NoorIcon(NoorGlyph.noor, size: 25),
      selectedIcon: const NoorIcon(NoorGlyph.noor, size: 25),
      label: 'AI',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _index,
          children: const <Widget>[
            HomeScreen(),
            SurahListScreen(),
            TajweedScreen(),
            HifzScreen(),
            CompanionScreen(),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: noor.gold.withValues(alpha: 0.22)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: noor.isDark ? 0.35 : 0.07),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: NavigationBar(
                height: 68,
                backgroundColor: Colors.transparent,
                elevation: 0,
                indicatorColor: noor.gold.withValues(alpha: 0.18),
                selectedIndex: _index,
                onDestinationSelected: (index) => setState(() => _index = index),
                destinations: _destinations,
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
      width: 26,
      height: 26,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 0,
            top: 1,
            child: NoorIcon(glyph, size: 21, strokeWidth: 1.5),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: NoorIcon(ornament, size: 12, strokeWidth: 1.7),
          ),
        ],
      ),
    );
  }
}
