import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'bootstrap.dart';
import 'core/config/env.dart';
import 'core/notifications/reminder_service.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/ai_repository_impl.dart';
import 'data/repositories/quran_asset_repository.dart';
import 'data/repositories/study_repository_impl.dart';
import 'data/sources/llm_client.dart';
import 'data/sources/preferences_store.dart';
import 'data/sources/supabase_media_source.dart';
import 'data/sources/supabase_study_data_source.dart';
import 'domain/repositories/quran_repository.dart';
import 'state/accessibility_controller.dart';
import 'state/ai_controller.dart';
import 'state/audio_controller.dart';
import 'state/auth_controller.dart';
import 'state/display_controller.dart';
import 'state/locale_controller.dart';
import 'state/media_controller.dart';
import 'state/settings_controller.dart';
import 'state/study_controller.dart';
import 'core/l10n/noor_l10n.dart';
import 'presentation/app_gate.dart';

class NoorApp extends StatefulWidget {
  const NoorApp({super.key, required this.bootstrap});

  final AppBootstrap bootstrap;

  @override
  State<NoorApp> createState() => _NoorAppState();
}

class _NoorAppState extends State<NoorApp> {
  late final QuranAssetRepository _quran;
  late final StudyRepositoryImpl _repository;
  late final AiRepositoryImpl _aiRepository;
  late final StudyController _study;
  late final SettingsController _settings;
  late final AudioController _audio;
  late final AiController _ai;
  late final AuthController _auth;
  late final MediaController _media;
  late final LocaleController _locale;
  late final DisplayController _display;
  late final AccessibilityController _accessibility;
  StreamSubscription<void>? _remoteChanges;
  bool _remoteSync = false;

  @override
  void initState() {
    super.initState();
    _quran = QuranAssetRepository();
    _repository = StudyRepositoryImpl(widget.bootstrap.dataSource);
    _aiRepository = AiRepositoryImpl(
      client: LlmClient(EnvConfig.llm),
      study: _repository,
      quran: _quran,
    );
    _study = StudyController(quran: _quran, repository: _repository);
    _settings = SettingsController(_repository);
    _audio = AudioController();
    _ai = AiController(repository: _aiRepository, study: _repository, quran: _quran);
    _auth = AuthController(
      widget.bootstrap.auth,
      preferences: widget.bootstrap.preferences,
      onUserChanged: (uid) async {
        await _study.hydrate(uid);
        final source = widget.bootstrap.dataSource;
        if (source is SupabaseStudyDataSource) {
          await source.flushPending();
        }
        _settings.sync();
        await _ai.load();
        await _media.load();
        final preferences = widget.bootstrap.preferences;
        if (preferences.remindersEnabled) {
          final minutes = preferences.reminderMinutes;
          await widget.bootstrap.reminders.scheduleDailyReminder(
            time: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
            dueCount: _study.dueVerses().length,
          );
        }
      },
    );
    _media = MediaController(
      SupabaseMediaSource(enabled: widget.bootstrap.supabaseReady),
    );
    _locale = LocaleController(widget.bootstrap.preferences);
    _display = DisplayController();
    _accessibility = AccessibilityController();
    _auth.start();
    _study.loadQuran();
    _media.load();
    final source = widget.bootstrap.dataSource;
    if (source is SupabaseStudyDataSource) {
      _remoteChanges = source.remoteChanges.listen((_) async {
        final uid = _auth.user?.uid;
        if (uid == null || _remoteSync) return;
        _remoteSync = true;
        try {
          await _study.hydrate(uid);
        } finally {
          _remoteSync = false;
        }
      });
    }
  }

  @override
  void dispose() {
    unawaited(_remoteChanges?.cancel());
    final source = widget.bootstrap.dataSource;
    if (source is SupabaseStudyDataSource) {
      unawaited(source.disposeRealtime());
    }
    _locale.dispose();
    _display.dispose();
    _accessibility.dispose();
    _media.dispose();
    _auth.dispose();
    _ai.dispose();
    _audio.dispose();
    _settings.dispose();
    _study.dispose();
    super.dispose();
  }

  ThemeMode _themeMode(String value) => switch (value) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  /// Stronger outlines and text colours when high contrast is on.
  /// The Noor palette itself is kept, only its ink is pushed to pure
  /// black/white for readability.
  ThemeData _contrast(ThemeData base, bool enabled) {
    if (!enabled) return base;
    final ink = base.brightness == Brightness.light ? Colors.black : Colors.white;
    final noor = base.extension<NoorTheme>();
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        onSurface: ink,
        onSurfaceVariant: ink,
        outline: ink,
        outlineVariant: ink.withValues(alpha: 0.7),
      ),
      extensions: <ThemeExtension<dynamic>>[
        if (noor != null) noor.copyWith(goldInk: ink, accent: ink),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: <SingleChildWidget>[
        ChangeNotifierProvider.value(value: _study),
        ChangeNotifierProvider.value(value: _settings),
        ChangeNotifierProvider.value(value: _audio),
        ChangeNotifierProvider.value(value: _ai),
        ChangeNotifierProvider.value(value: _auth),
        ChangeNotifierProvider.value(value: _media),
        ChangeNotifierProvider.value(value: _locale),
        ChangeNotifierProvider.value(value: _display),
        ChangeNotifierProvider.value(value: _accessibility),
        Provider<ReminderService>.value(value: widget.bootstrap.reminders),
        Provider<PreferencesStore>.value(value: widget.bootstrap.preferences),
        Provider<QuranRepository>.value(value: _quran),
      ],
      child: Consumer4<SettingsController, LocaleController, DisplayController,
          AccessibilityController>(
        builder: (context, settings, locale, display, accessibility, _) {
          final strings = NoorStrings(locale.language);
          final seed = display.dynamicColor ? display.seed : null;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Noor AI',
            theme: _contrast(buildTheme(Brightness.light, seed: seed), accessibility.highContrast),
            darkTheme: _contrast(
              buildTheme(Brightness.dark, amoled: display.amoledDark, seed: seed),
              accessibility.highContrast,
            ),
            themeMode: _themeMode(settings.themeMode),
            locale: locale.language.locale,
            supportedLocales:
                AppLanguage.values.map((language) => language.locale).toList(growable: false),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(accessibility.textScale),
                  highContrast: accessibility.highContrast,
                ),
                child: NoorLocalizations(
                  strings: strings,
                  child: Directionality(
                    textDirection: strings.isRtl ? TextDirection.rtl : TextDirection.ltr,
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              );
            },
            home: AppGate(preferences: widget.bootstrap.preferences),
          );
        },
      ),
    );
  }
}
