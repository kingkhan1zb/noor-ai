import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// Blocks the app after a password sign-in until the aal2 TOTP code is given.
class MfaChallengeScreen extends StatefulWidget {
  const MfaChallengeScreen({super.key});

  @override
  State<MfaChallengeScreen> createState() => _MfaChallengeScreenState();
}

class _MfaChallengeScreenState extends State<MfaChallengeScreen> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify(AuthController auth) async {
    final strings = context.strings;
    final code = _code.text.trim();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.t('profile.mfaInvalidCode'))),
      );
      return;
    }
    await auth.verifyMfaCode(code);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(NoorRadii.large),
                    child: Container(
                      padding: const EdgeInsets.all(24),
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
                        child: Column(
                          children: <Widget>[
                            NoorIcon(
                              NoorGlyph.medallion,
                              size: 56,
                              color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              strings.t('profile.mfaPendingTitle'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strings.t('profile.mfaPendingBody'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TextField(
                          controller: _code,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 6,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 8),
                          decoration: InputDecoration(
                            labelText: strings.t('profile.mfaCode'),
                            counterText: '',
                          ),
                          onSubmitted: (_) => _verify(auth),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: auth.busy ? null : () => _verify(auth),
                          child: auth.busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(strings.t('profile.mfaVerify')),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: auth.busy ? null : auth.signOut,
                          child: Text(strings.t('profile.signOut')),
                        ),
                        if (auth.error != null) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            auth.error!,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.error),
                          ),
                        ],
                      ],
                    ),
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
