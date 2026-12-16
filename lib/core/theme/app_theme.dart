import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The Noor palette: "Emerald & Gold".
///
/// Light mode is a warm parchment page ("Parchment Day"); dark mode is a deep
/// ink-green night ("Midnight Noor"). The legacy names at the bottom of this
/// class are kept as aliases because other parts of the codebase and the
/// existing tests refer to them.
class NoorColors {
  const NoorColors._();

  // ── Parchment Day ────────────────────────────────────────────────────────
  static const parchment = Color(0xFFFBF6EA);
  static const paper = Color(0xFFFFFFFF);
  static const paperWarm = Color(0xFFFFFCF4);
  static const ink = Color(0xFF1B2A26);
  static const mutedInk = Color(0xFF5C6E66);
  static const emerald = Color(0xFF0F6B54);
  static const emeraldDeep = Color(0xFF0A4A3B);
  static const emeraldContainer = Color(0xFFD8F0E5);
  static const gold = Color(0xFFB8892B);
  static const goldInk = Color(0xFF8A6414);

  /// Darker gold for small text on light surfaces (WCAG AA on parchment).
  static const goldInkStrong = Color(0xFF6F500D);
  static const lapis = Color(0xFF1F4E8C);
  static const outlineSand = Color(0xFFE3D9C3);

  // ── Midnight Noor ────────────────────────────────────────────────────────
  static const midnight = Color(0xFF07120F);
  static const midnightSurface = Color(0xFF0E1D19);
  static const midnightHigh = Color(0xFF14292A);
  static const mint = Color(0xFF4FD1A1);
  static const mintSoft = Color(0xFFB8EAD8);
  static const goldLight = Color(0xFFE0B955);
  static const lapisLight = Color(0xFF7FA8E6);
  static const moonText = Color(0xFFEDF3EF);
  static const mutedMoon = Color(0xFF9DB3A9);
  static const outlineMidnight = Color(0xFF1F3A33);

  // ── Reader pages ─────────────────────────────────────────────────────────
  static const readerDayPage = Color(0xFFFBF3E1);
  static const readerDayInk = Color(0xFF1A2622);
  static const readerNightPage = Color(0xFF0A1714);
  static const readerNightInk = Color(0xFFF0E9D6);

  // ── Legacy aliases (kept for compatibility) ──────────────────────────────
  static const cyan = emerald;
  static const slate950 = ink;
  static const slate900 = midnight;
  static const slate800 = midnightSurface;
  static const slate700 = midnightHigh;
  static const walnut = goldInk;
  static const sand = parchment;
  static const muted = mutedMoon;
}

/// Bundled font families. All fonts ship with the app so it works offline.
class NoorFonts {
  const NoorFonts._();

  /// Arabic Qur'an text.
  static const quran = 'AmiriQuran';
  static const quranFallback = 'ScheherazadeNew';

  /// Arabic headings and surah names.
  static const arabicHeading = 'ReemKufi';

  /// Latin headings.
  static const heading = 'Lora';

  /// Latin body and UI.
  static const body = 'NunitoSans';
}

/// Shared corner radii for the soft, paper-like Noor surfaces.
class NoorRadii {
  const NoorRadii._();

  static const double small = 12;
  static const double medium = 18;
  static const double card = 22;
  static const double large = 30;
  static const double pill = 999;
}

/// Theme extension carrying the decorative half of the Noor design system:
/// gold accents, pattern opacity, gradients and radii.
@immutable
class NoorTheme extends ThemeExtension<NoorTheme> {
  const NoorTheme({
    required this.gold,
    required this.goldInk,
    required this.accent,
    required this.patternOpacity,
    required this.heroGradient,
    required this.cardGradient,
    required this.pageGradient,
    required this.isDark,
    this.cardRadius = NoorRadii.card,
    this.largeRadius = NoorRadii.large,
    this.smallRadius = NoorRadii.small,
  });

  final Color gold;
  final Color goldInk;

  /// Bright accent for highlights and glows: mint on midnight, emerald on
  /// parchment.
  final Color accent;
  final double patternOpacity;
  final List<Color> heroGradient;
  final List<Color> cardGradient;
  final List<Color> pageGradient;
  final bool isDark;
  final double cardRadius;
  final double largeRadius;
  final double smallRadius;

  static const light = NoorTheme(
    gold: NoorColors.gold,
    goldInk: NoorColors.goldInk,
    accent: NoorColors.emerald,
    patternOpacity: 0.055,
    heroGradient: <Color>[Color(0xFFFDF8EC), Color(0xFFF1E8D3), Color(0xFFE3EFE6)],
    cardGradient: <Color>[NoorColors.paper, NoorColors.paperWarm],
    pageGradient: <Color>[NoorColors.parchment, Color(0xFFF7F0E1)],
    isDark: false,
  );

  static const dark = NoorTheme(
    gold: NoorColors.goldLight,
    goldInk: NoorColors.goldLight,
    accent: NoorColors.mint,
    patternOpacity: 0.075,
    heroGradient: <Color>[Color(0xFF0B1A16), Color(0xFF0E201C), Color(0xFF0A1512)],
    cardGradient: <Color>[NoorColors.midnightSurface, NoorColors.midnightHigh],
    pageGradient: <Color>[NoorColors.midnight, Color(0xFF0A1613)],
    isDark: true,
  );

  /// Safe accessor: the reader widget tests mount screens under the default
  /// Material theme, which has no Noor extension.
  static NoorTheme of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<NoorTheme>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  NoorTheme copyWith({
    Color? gold,
    Color? goldInk,
    Color? accent,
    double? patternOpacity,
    List<Color>? heroGradient,
    List<Color>? cardGradient,
    List<Color>? pageGradient,
    bool? isDark,
    double? cardRadius,
    double? largeRadius,
    double? smallRadius,
  }) {
    return NoorTheme(
      gold: gold ?? this.gold,
      goldInk: goldInk ?? this.goldInk,
      accent: accent ?? this.accent,
      patternOpacity: patternOpacity ?? this.patternOpacity,
      heroGradient: heroGradient ?? this.heroGradient,
      cardGradient: cardGradient ?? this.cardGradient,
      pageGradient: pageGradient ?? this.pageGradient,
      isDark: isDark ?? this.isDark,
      cardRadius: cardRadius ?? this.cardRadius,
      largeRadius: largeRadius ?? this.largeRadius,
      smallRadius: smallRadius ?? this.smallRadius,
    );
  }

  @override
  NoorTheme lerp(covariant NoorTheme? other, double t) {
    if (other == null) return this;
    return NoorTheme(
      gold: Color.lerp(gold, other.gold, t)!,
      goldInk: Color.lerp(goldInk, other.goldInk, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      patternOpacity: lerpDouble(patternOpacity, other.patternOpacity, t),
      heroGradient: _lerpColors(heroGradient, other.heroGradient, t),
      cardGradient: _lerpColors(cardGradient, other.cardGradient, t),
      pageGradient: _lerpColors(pageGradient, other.pageGradient, t),
      isDark: t < 0.5 ? isDark : other.isDark,
      cardRadius: lerpDouble(cardRadius, other.cardRadius, t),
      largeRadius: lerpDouble(largeRadius, other.largeRadius, t),
      smallRadius: lerpDouble(smallRadius, other.smallRadius, t),
    );
  }

  static double lerpDouble(double a, double b, double t) => a + (b - a) * t;

  static List<Color> _lerpColors(List<Color> a, List<Color> b, double t) {
    final length = a.length < b.length ? a.length : b.length;
    return <Color>[
      for (var i = 0; i < length; i++)
        Color.lerp(a[i], b[i], t) ?? a[i],
    ];
  }
}

/// A calm fade-through page transition used for every pushed route.
class NoorPageTransitionsBuilder extends PageTransitionsBuilder {
  const NoorPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Builds the Noor theme.
///
/// [amoled] swaps the Midnight Noor surfaces for pure black (dark only) and
/// [seed] re-tints the Material accents while the Noor paper/night surfaces and
/// gold ornaments stay intact.
ThemeData buildTheme(Brightness brightness, {bool amoled = false, Color? seed}) {
  final dark = brightness == Brightness.dark;
  final amoledDark = dark && amoled;
  var noor = dark ? NoorTheme.dark : NoorTheme.light;

  // A stored accent seed stands in for the platform's Material You colour.
  final seeded = seed == null ? null : ColorScheme.fromSeed(seedColor: seed, brightness: brightness);

  final primary = seeded?.primary ?? NoorColors.emerald;
  final onPrimary = seeded?.onPrimary ?? (dark ? NoorColors.moonText : Colors.white);
  var background = dark ? NoorColors.midnight : NoorColors.parchment;
  var surface = dark ? NoorColors.midnightSurface : NoorColors.paper;
  final onSurface = dark ? NoorColors.moonText : NoorColors.ink;
  final onSurfaceVariant = dark ? NoorColors.mutedMoon : NoorColors.mutedInk;
  var outline = dark ? NoorColors.outlineMidnight : NoorColors.outlineSand;
  var outlineVariant = dark ? const Color(0xFF17302A) : const Color(0xFFEFE7D6);
  var high = dark ? NoorColors.midnightHigh : const Color(0xFFF4EEDF);
  var highest = dark ? const Color(0xFF1B3634) : const Color(0xFFEFE7D6);
  final error = dark ? const Color(0xFFFF8A80) : const Color(0xFFB3261E);
  var inputFill = dark ? const Color(0xFF0B1815) : NoorColors.paperWarm;

  if (amoledDark) {
    background = Colors.black;
    surface = Colors.black;
    outline = const Color(0xFF2B2B2B);
    outlineVariant = const Color(0xFF1B1B1B);
    high = const Color(0xFF0C0C0C);
    highest = const Color(0xFF161616);
    inputFill = const Color(0xFF070707);
    noor = noor.copyWith(
      heroGradient: const <Color>[Colors.black, Color(0xFF060606), Color(0xFF0B0B0B)],
      cardGradient: const <Color>[Colors.black, Color(0xFF0B0B0B)],
      pageGradient: const <Color>[Colors.black, Color(0xFF050505)],
    );
  }

  final scheme = ColorScheme(
    brightness: brightness,
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: seeded?.primaryContainer ??
        (dark ? const Color(0xFF123B31) : NoorColors.emeraldContainer),
    onPrimaryContainer:
        seeded?.onPrimaryContainer ?? (dark ? NoorColors.mintSoft : const Color(0xFF063D2F)),
    secondary: seeded?.secondary ?? (dark ? NoorColors.lapisLight : NoorColors.lapis),
    onSecondary: seeded?.onSecondary ?? (dark ? const Color(0xFF0A1B2E) : Colors.white),
    secondaryContainer:
        seeded?.secondaryContainer ?? (dark ? const Color(0xFF1B3557) : const Color(0xFFE3ECF9)),
    onSecondaryContainer: seeded?.onSecondaryContainer ??
        (dark ? const Color(0xFFD6E4FA) : const Color(0xFF0B2342)),
    tertiary: dark ? NoorColors.goldLight : NoorColors.gold,
    onTertiary: dark ? const Color(0xFF241A04) : const Color(0xFF2B1E05),
    tertiaryContainer: dark ? const Color(0xFF3D2F0E) : const Color(0xFFF6EBCE),
    onTertiaryContainer: dark ? const Color(0xFFF6E3AE) : const Color(0xFF4A3510),
    error: error,
    onError: dark ? const Color(0xFF2A0603) : Colors.white,
    errorContainer: dark ? const Color(0xFF4A1410) : const Color(0xFFFFDAD6),
    onErrorContainer: dark ? const Color(0xFFFFDAD6) : const Color(0xFF410002),
    surface: surface,
    onSurface: onSurface,
    surfaceContainerLowest: dark ? (amoledDark ? Colors.black : NoorColors.midnight) : Colors.white,
    surfaceContainerLow:
        dark ? (amoledDark ? const Color(0xFF070707) : const Color(0xFF0B1815)) : NoorColors.paperWarm,
    surfaceContainer: dark ? surface : NoorColors.parchment,
    surfaceContainerHigh: high,
    surfaceContainerHighest: highest,
    onSurfaceVariant: onSurfaceVariant,
    outline: outline,
    outlineVariant: outlineVariant,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: dark ? NoorColors.moonText : NoorColors.ink,
    onInverseSurface: dark ? NoorColors.midnight : NoorColors.parchment,
    inversePrimary: seeded?.inversePrimary ?? (dark ? NoorColors.emerald : NoorColors.mint),
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
  );

  final textTheme = _buildTextTheme(base.textTheme, onSurface, onSurfaceVariant, dark);

  return base.copyWith(
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[noor],
    iconTheme: IconThemeData(color: onSurface),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      systemOverlayStyle: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      titleTextStyle: TextStyle(
        fontFamily: NoorFonts.heading,
        fontSize: 21,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NoorRadii.card),
        side: BorderSide(color: outline.withValues(alpha: dark ? 1 : 0.85)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: dark
          ? noor.gold.withValues(alpha: 0.16)
          : NoorColors.cyan.withValues(alpha: 0.18),
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: NoorFonts.body,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.15,
          color: states.contains(WidgetState.selected) ? onSurface : onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? noor.accent : onSurfaceVariant,
          size: 24,
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: surface,
      modalBarrierColor: Colors.black.withValues(alpha: dark ? 0.6 : 0.35),
      dragHandleColor: outline,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(NoorRadii.large)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.large)),
      titleTextStyle: TextStyle(
        fontFamily: NoorFonts.heading,
        fontSize: 21,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      contentTextStyle: textTheme.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: TextStyle(
        fontFamily: NoorFonts.body,
        fontSize: 14,
        color: scheme.onInverseSurface,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium)),
      insetPadding: const EdgeInsets.all(16),
      elevation: 2,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      hintStyle: TextStyle(color: onSurfaceVariant.withValues(alpha: 0.75), fontFamily: NoorFonts.body),
      labelStyle: TextStyle(color: onSurfaceVariant, fontFamily: NoorFonts.body),
      floatingLabelStyle: TextStyle(color: primary, fontFamily: NoorFonts.body, fontWeight: FontWeight.w600),
      prefixIconColor: onSurfaceVariant,
      suffixIconColor: onSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        borderSide: BorderSide(color: outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        borderSide: BorderSide(color: outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        borderSide: BorderSide(color: primary, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        borderSide: BorderSide(color: error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        borderSide: BorderSide(color: error, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? noor.accent : primary,
        foregroundColor: dark ? NoorColors.midnight : Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
        textStyle: const TextStyle(
          fontFamily: NoorFonts.body,
          fontWeight: FontWeight.w700,
          fontSize: 15,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: dark ? noor.accent : NoorColors.emeraldDeep,
        side: BorderSide(color: dark ? outline : NoorColors.emerald.withValues(alpha: 0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontFamily: NoorFonts.body, fontWeight: FontWeight.w700, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? noor.gold : NoorColors.emeraldDeep,
        textStyle: const TextStyle(fontFamily: NoorFonts.body, fontWeight: FontWeight.w700, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.small)),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: dark ? high : NoorColors.paper,
      selectedColor: dark ? const Color(0xFF123B31) : NoorColors.emeraldContainer,
      disabledColor: highest,
      side: BorderSide(color: outline),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      labelStyle: TextStyle(
        fontFamily: NoorFonts.body,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: NoorFonts.body,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: dark ? NoorColors.mintSoft : const Color(0xFF063D2F),
      ),
      checkmarkColor: dark ? noor.accent : primary,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (dark ? const Color(0xFF123B31) : NoorColors.emeraldContainer)
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? (dark ? NoorColors.mintSoft : const Color(0xFF063D2F))
              : onSurfaceVariant,
        ),
        side: WidgetStateProperty.all(BorderSide(color: outline)),
        textStyle: WidgetStateProperty.all(
          const TextStyle(fontFamily: NoorFonts.body, fontWeight: FontWeight.w600, fontSize: 12.5),
        ),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.small + 2)),
        ),
      ),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: dark ? noor.accent : primary,
      thumbColor: dark ? noor.gold : NoorColors.gold,
      overlayColor: noor.gold.withValues(alpha: 0.14),
      inactiveTrackColor: outline,
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
      valueIndicatorColor: scheme.inverseSurface,
      valueIndicatorTextStyle: TextStyle(
        color: scheme.onInverseSurface,
        fontFamily: NoorFonts.body,
        fontWeight: FontWeight.w700,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium)),
      textStyle: TextStyle(fontFamily: NoorFonts.body, fontSize: 14, color: onSurface),
    ),
    dividerTheme: DividerThemeData(color: outlineVariant, thickness: 1, space: 1),
    listTileTheme: ListTileThemeData(
      iconColor: onSurfaceVariant,
      textColor: onSurface,
      titleTextStyle: TextStyle(
        fontFamily: NoorFonts.body,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: onSurface,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: NoorFonts.body,
        fontSize: 13,
        height: 1.4,
        color: onSurfaceVariant,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium)),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: dark ? noor.accent : primary,
      foregroundColor: dark ? NoorColors.midnight : Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(NoorRadii.medium + 2)),
      extendedTextStyle: const TextStyle(fontFamily: NoorFonts.body, fontWeight: FontWeight.w700),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: dark ? noor.accent : primary,
      linearTrackColor: outline.withValues(alpha: 0.35),
      circularTrackColor: outline.withValues(alpha: 0.35),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(color: scheme.onInverseSurface, fontSize: 12, fontFamily: NoorFonts.body),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: NoorPageTransitionsBuilder(),
        TargetPlatform.iOS: NoorPageTransitionsBuilder(),
        TargetPlatform.macOS: NoorPageTransitionsBuilder(),
        TargetPlatform.windows: NoorPageTransitionsBuilder(),
        TargetPlatform.linux: NoorPageTransitionsBuilder(),
        TargetPlatform.fuchsia: NoorPageTransitionsBuilder(),
      },
    ),
  );
}

TextTheme _buildTextTheme(TextTheme base, Color onSurface, Color muted, bool dark) {
  final headings = TextStyle(
    fontFamily: NoorFonts.heading,
    color: onSurface,
    height: 1.18,
    fontWeight: FontWeight.w600,
  );
  final body = TextStyle(
    fontFamily: NoorFonts.body,
    color: onSurface,
    height: 1.5,
  );
  return base.copyWith(
    displayLarge: headings.copyWith(fontSize: 48, fontWeight: FontWeight.w700, letterSpacing: -0.5),
    displayMedium: headings.copyWith(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: -0.4),
    displaySmall: headings.copyWith(fontSize: 34, fontWeight: FontWeight.w700),
    headlineLarge: headings.copyWith(fontSize: 30, fontWeight: FontWeight.w700),
    headlineMedium: headings.copyWith(fontSize: 26, fontWeight: FontWeight.w700),
    headlineSmall: headings.copyWith(fontSize: 22, fontWeight: FontWeight.w600),
    titleLarge: headings.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
    titleMedium: headings.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
    titleSmall: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.1),
    bodyLarge: body.copyWith(fontSize: 16),
    bodyMedium: body.copyWith(fontSize: 14.5),
    bodySmall: body.copyWith(fontSize: 12.5, color: muted, height: 1.45),
    labelLarge: body.copyWith(fontSize: 14, fontWeight: FontWeight.w700, letterSpacing: 0.1),
    labelMedium: body.copyWith(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.2),
    labelSmall: body.copyWith(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.3, color: muted),
  );
}
