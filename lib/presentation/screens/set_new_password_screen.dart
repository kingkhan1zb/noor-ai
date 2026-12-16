import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_controller.dart';
import '../widgets/noor_ornaments.dart';

/// Shown after a password-recovery link signs the user in: they choose a new
/// password before continuing to the app.
class SetNewPasswordScreen extends StatefulWidget {
  const SetNewPasswordScreen({super.key});

  @override
  State<SetNewPasswordScreen> createState() => _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends State<SetNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final strings = context.strings;
    final updated = await auth.updatePassword(_password.text);
    if (!mounted) return;
    if (updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.t('recovery.done'))),
      );
    }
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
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
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: theme.colorScheme.surface.withValues(alpha: noor.isDark ? 0.25 : 0.6),
                                border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
                              ),
                              child: Icon(Icons.lock_reset_rounded, color: noor.goldInk, size: 28),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(strings.t('recovery.title'), style: theme.textTheme.titleLarge),
                                  const SizedBox(height: 4),
                                  Text(
                                    strings.t('recovery.subtitle'),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SoftCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            autofillHints: const <String>[AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: strings.t('recovery.newPassword'),
                              prefixIcon: const Icon(Icons.lock_outline_rounded),
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? strings.t('auth.showPassword')
                                    : strings.t('auth.hidePassword'),
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (value) => value != null && value.length >= 6
                                ? null
                                : strings.t('auth.minPassword'),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirm,
                            obscureText: _obscure,
                            autofillHints: const <String>[AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: strings.t('recovery.confirmPassword'),
                              prefixIcon: const Icon(Icons.lock_reset_rounded),
                            ),
                            validator: (value) => value == _password.text
                                ? null
                                : strings.t('auth.passwordMismatch'),
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: auth.busy ? null : () => _submit(auth),
                            child: auth.busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : Text(strings.t('recovery.update')),
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: auth.busy ? null : auth.cancelRecovery,
                            child: Text(strings.t('recovery.notNow')),
                          ),
                          if (auth.error != null) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(
                              auth.error!,
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: theme.colorScheme.error),
                            ),
                          ],
                        ],
                      ),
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
