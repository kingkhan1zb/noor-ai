import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';

/// Build-time CAPTCHA settings.
///
/// The site key is public (it is embedded in the page), so it is injected with
/// `--dart-define=CAPTCHA_SITE_KEY=...`. The matching secret key lives only in
/// the Supabase dashboard (Authentication → Attack Protection → CAPTCHA).
class CaptchaConfig {
  const CaptchaConfig._();

  static const String siteKey = String.fromEnvironment('CAPTCHA_SITE_KEY');

  static bool get isConfigured => siteKey.isNotEmpty;

  /// CAPTCHA only makes sense in the browser; native apps use attestation.
  static bool get enabled => kIsWeb && isConfigured;
}

/// Which provider the site key belongs to (both are supported by Supabase).
enum CaptchaProvider {
  hCaptcha('hCaptcha'),
  turnstile('Cloudflare Turnstile');

  const CaptchaProvider(this.label);

  final String label;
}

/// CAPTCHA slot shared by sign-in, sign-up and password reset.
///
/// The token produced here is passed to `AuthController.signIn`,
/// `AuthController.register` or `AuthController.sendPasswordReset` as
/// `captchaToken`, and from there to Supabase.
///
/// TODO(captcha): rendering a real challenge needs a provider widget
/// (`hcaptcha_flutter`, or a small `package:web` wrapper for Turnstile), which
/// is not a dependency yet. Until one is added this renders an honest
/// placeholder on web when a site key is configured, and nothing at all
/// otherwise. To finish the feature:
///   1. add the provider package and render it here, calling [onToken] with
///      the solved token (and with null when it expires);
///   2. set `CAPTCHA_SITE_KEY` at build time;
///   3. enable CAPTCHA in the Supabase dashboard and paste the secret key.
class CaptchaChallenge extends StatelessWidget {
  const CaptchaChallenge({
    super.key,
    required this.onToken,
    this.provider = CaptchaProvider.hCaptcha,
  });

  /// Receives the solved token, or null when it expired / failed.
  final ValueChanged<String?> onToken;

  final CaptchaProvider provider;

  @override
  Widget build(BuildContext context) {
    if (!CaptchaConfig.enabled) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final strings = context.strings;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.small),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.6)),
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified_user_outlined, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.profile('profile.captchaTitle'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.profile('profile.captchaWidgetMissing'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
