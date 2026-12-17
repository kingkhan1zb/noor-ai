import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/phase5_strings.dart';
import '../../../core/l10n/settings_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/sources/quran_translation_source.dart';
import '../../../state/display_controller.dart';
import '../../../state/locale_controller.dart';
import '../../../state/settings_controller.dart';
import '../../widgets/noor_ornaments.dart';
import '../about/about_screen.dart';
import '../about/privacy_screen.dart';
import '../profile_screen.dart';
import 'accessibility_tile.dart';
import 'download_manager_screen.dart';
import 'fiqh_school_tile.dart';

/// One place for appearance, language, reading preferences and account links.
///
/// Everything here is backed by existing controllers: [SettingsController] for
/// the synced study settings, [LocaleController] for the UI language and
/// [DisplayController] for the local AMOLED / dynamic-colour options.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  /// Accent seeds offered for dynamic colour. All are deep enough to keep the
  /// Noor surfaces readable in both light and dark themes.
  static const List<Color> accentSeeds = <Color>[
    Color(0xFF0F6B54), // Noor emerald
    Color(0xFFB8892B), // Gold
    Color(0xFF1F4E8C), // Lapis
    Color(0xFF7A3E6E), // Plum
    Color(0xFF9B4B3A), // Terracotta
    Color(0xFF2F6E6B), // Teal
  ];

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final settings = context.watch<SettingsController>();
    final locale = context.watch<LocaleController>();
    final display = context.watch<DisplayController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final translation = TranslationEdition.resolve(settings.translationEdition);
    String s(String key) => strings.settings(key);

    return Scaffold(
      appBar: AppBar(title: Text(s('settings.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Row(
                children: <Widget>[
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: noor.isDark ? 0.45 : 0.7,
                      ),
                      border: Border.all(color: noor.gold.withValues(alpha: 0.3)),
                    ),
                    child: Center(
                      child: NoorLogoMark(size: 34),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Noor AI',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontFamily: NoorFonts.heading,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(s('settings.subtitle'), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: s('settings.appearance'),
              subtitle: s('settings.appearanceSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(s('settings.theme'), style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final mode in const <String>['system', 'light', 'dark'])
                        ChoiceChip(
                          label: Text(s('settings.theme.$mode')),
                          selected: settings.themeMode == mode,
                          onSelected: (_) => settings.setThemeMode(mode),
                        ),
                    ],
                  ),
                  const Divider(height: 28),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.dark_mode_outlined),
                    title: Text(s('settings.amoled')),
                    subtitle: Text(s('settings.amoledBody')),
                    value: display.amoledDark,
                    onChanged: display.setAmoledDark,
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.palette_outlined),
                    title: Text(s('settings.dynamic')),
                    subtitle: Text(s('settings.dynamicBody')),
                    value: display.dynamicColor,
                    onChanged: display.setDynamicColor,
                  ),
                  if (display.dynamicColor) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(s('settings.seed'), style: theme.textTheme.titleSmall),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: <Widget>[
                        for (final accent in accentSeeds)
                          _SeedSwatch(
                            color: accent,
                            selected: display.seedValue == accent.toARGB32(),
                            onTap: () => display.setSeed(accent),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: s('settings.language'),
              subtitle: s('settings.languageSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: DropdownButtonFormField<AppLanguage>(
                initialValue: locale.language,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s('settings.language'),
                  prefixIcon: const Icon(Icons.translate_rounded),
                ),
                items: <DropdownMenuItem<AppLanguage>>[
                  for (final language in AppLanguage.values)
                    DropdownMenuItem<AppLanguage>(
                      value: language,
                      child: Text(language.nativeLabel),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) locale.setLanguage(value);
                },
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: s('settings.reading'),
              subtitle: s('settings.readingSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(s('settings.fontSize'), style: theme.textTheme.titleSmall),
                      ),
                      Text(
                        settings.fontSize.round().toString(),
                        style: theme.textTheme.titleSmall?.copyWith(color: noor.goldInk),
                      ),
                    ],
                  ),
                  Slider(
                    value: settings.fontSize,
                    min: 18,
                    max: 44,
                    divisions: 13,
                    label: settings.fontSize.round().toString(),
                    onChanged: settings.setFontSize,
                  ),
                  const Divider(height: 22),
                  Text(s('settings.readerTheme'), style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        avatar: const Icon(Icons.light_mode_rounded, size: 18),
                        label: Text(s('settings.readerDay')),
                        showCheckmark: false,
                        selected: settings.readerTheme != 'night',
                        onSelected: (_) => settings.setReaderTheme('day'),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.dark_mode_rounded, size: 18),
                        label: Text(s('settings.readerNight')),
                        showCheckmark: false,
                        selected: settings.readerTheme == 'night',
                        onSelected: (_) => settings.setReaderTheme('night'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: s('settings.quranTranslation'),
              subtitle: s('settings.quranTranslationSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('translation-language-${translation.languageCode}'),
                    initialValue: translation.languageCode,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s('settings.translationLanguage'),
                      prefixIcon: const Icon(Icons.language_rounded),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final code in TranslationEdition.languageCodes)
                        DropdownMenuItem<String>(
                          value: code,
                          child: Text(
                            TranslationEdition.forLanguage(code).first.languageNativeName,
                          ),
                        ),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      final editions = TranslationEdition.forLanguage(value);
                      if (editions.isNotEmpty) settings.setTranslationEdition(editions.first.id);
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey<String>('translation-edition-${translation.languageCode}'),
                    initialValue: translation.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: s('settings.translationEdition'),
                      prefixIcon: const Icon(Icons.menu_book_rounded),
                    ),
                    items: <DropdownMenuItem<String>>[
                      for (final edition in TranslationEdition.forLanguage(translation.languageCode))
                        DropdownMenuItem<String>(
                          value: edition.id,
                          child: Text(strings.t(edition.labelKey)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) settings.setTranslationEdition(value);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const FiqhSchoolTile(),
            const SizedBox(height: 12),
            const AccessibilityTile(),
            const SizedBox(height: 12),
            SoftCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.download_outlined),
                title: Text(context.p5('downloads.hubCard')),
                subtitle: Text(context.p5('downloads.hubCardBody')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const DownloadManagerScreen()),
                ),
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: s('settings.reminders'),
              subtitle: s('settings.remindersSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: Text(s('settings.reminders')),
                    subtitle: Text(s('settings.remindersSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, const ProfileScreen()),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: Text(s('settings.profile')),
                    subtitle: Text(s('settings.profileSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, const ProfileScreen()),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text(s('settings.about')),
                    subtitle: Text(s('settings.aboutSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, const AboutScreen()),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(s('settings.privacy')),
                    subtitle: Text(s('settings.privacySubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(context, const PrivacyScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            GoldRule(),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }
}

/// A round accent colour with a gold ring when selected.
class _SeedSwatch extends StatelessWidget {
  const _SeedSwatch({required this.color, required this.selected, required this.onTap});

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? noor.gold : Colors.transparent,
              width: 2.4,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: selected ? 10 : 4,
              ),
            ],
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: ThemeData.estimateBrightnessForColor(color) == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                )
              : null,
        ),
      ),
    );
  }
}
