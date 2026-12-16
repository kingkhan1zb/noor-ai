import 'package:flutter/material.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../widgets/noor_ornaments.dart';

class _OnboardingPage {
  const _OnboardingPage({
    required this.glyph,
    required this.arabic,
    required this.titleKey,
    required this.bodyKey,
  });

  final NoorGlyph glyph;
  final String arabic;
  final String titleKey;
  final String bodyKey;
}

const List<_OnboardingPage> _pages = <_OnboardingPage>[
  _OnboardingPage(
    glyph: NoorGlyph.rehal,
    arabic: 'اقرأ',
    titleKey: 'onboarding.read.title',
    bodyKey: 'onboarding.read.body',
  ),
  _OnboardingPage(
    glyph: NoorGlyph.tajweed,
    arabic: 'رتّل',
    titleKey: 'onboarding.tajweed.title',
    bodyKey: 'onboarding.tajweed.body',
  ),
  _OnboardingPage(
    glyph: NoorGlyph.hifz,
    arabic: 'احفظ',
    titleKey: 'onboarding.hifz.title',
    bodyKey: 'onboarding.hifz.body',
  ),
];

/// First-run introduction. Shown once; the flag lives in SharedPreferences
/// through `PreferencesStore`.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onComplete});

  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;
  bool _finishing = false;

  bool get _isLast => _index == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    await widget.onComplete();
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  SizedBox(
                    height: 48,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: AnimatedOpacity(
                        opacity: _isLast ? 0 : 1,
                        duration: const Duration(milliseconds: 200),
                        child: TextButton(
                          onPressed: _isLast || _finishing ? null : _finish,
                          child: Text(context.strings.t('onboarding.skip')),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: _pages.length,
                      onPageChanged: (index) => setState(() => _index = index),
                      itemBuilder: (context, index) => _OnboardingPageView(page: _pages[index]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: <Widget>[
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOut,
                          width: i == _index ? 26 : 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: i == _index
                                ? noor.gold
                                : theme.colorScheme.outline.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(NoorRadii.pill),
                          ),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _finishing ? null : _next,
                        child: Text(context.strings.t(_isLast ? 'onboarding.start' : 'onboarding.next')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({required this.page});

  final _OnboardingPage page;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final ink = noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(NoorRadii.large),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: noor.heroGradient,
                ),
                borderRadius: BorderRadius.circular(NoorRadii.large),
                border: Border.all(color: noor.gold.withValues(alpha: 0.25)),
              ),
              child: PatternBackdrop(
                arabesque: true,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 148,
                        height: 148,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.colorScheme.surface.withValues(alpha: noor.isDark ? 0.25 : 0.55),
                          border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
                        ),
                        child: Center(child: NoorIcon(page.glyph, size: 82, color: ink, strokeWidth: 1.2)),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        page.arabic,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: NoorFonts.arabicHeading,
                          fontSize: 34,
                          height: 1.3,
                          color: noor.goldInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        Text(
          context.strings.t(page.titleKey),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontFamily: NoorFonts.heading,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            context.strings.t(page.bodyKey),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}
