import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../state/auth_controller.dart';
import '../widgets/noor_ornaments.dart';

enum _AuthMode { signIn, signUp }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (_mode == _AuthMode.signIn) {
      await auth.signIn(_email.text.trim(), _password.text);
    } else {
      await auth.register(_email.text.trim(), _password.text);
      if (auth.error == null && auth.user == null) {
        _password.clear();
        _confirm.clear();
      }
    }
  }

  void _setMode(_AuthMode mode) {
    if (_mode == mode) return;
    setState(() => _mode = mode);
  }

  Future<void> _showForgotPassword(AuthController auth) async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(initialEmail: _email.text.trim()),
    );
    if (email != null && email.contains('@')) {
      _email.text = email;
      await auth.sendPasswordReset(email);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 860;
            final form = _buildForm(context, auth);
            if (wide) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Expanded(flex: 5, child: _AuthHero(compact: false)),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 4,
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 430),
                                child: form,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const _AuthHero(compact: true),
                      const SizedBox(height: 26),
                      form,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, AuthController auth) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final signUp = _mode == _AuthMode.signUp;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _ModeSwitch(mode: _mode, onChanged: _setMode),
          const SizedBox(height: 22),
          Text(
            signUp ? strings.t('auth.createTitle') : strings.t('auth.welcomeBack'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            signUp ? strings.t('auth.signUpSubtitle') : strings.t('auth.signInSubtitle'),
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            decoration: InputDecoration(
              labelText: strings.t('auth.email'),
              prefixIcon: const Icon(Icons.mail_outline_rounded),
            ),
            validator: (value) => value != null && value.contains('@')
                ? null
                : strings.t('auth.validEmail'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _password,
            obscureText: _obscurePassword,
            autofillHints: <String>[
              signUp ? AutofillHints.newPassword : AutofillHints.password,
            ],
            decoration: InputDecoration(
              labelText: strings.t('auth.password'),
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _obscurePassword
                    ? strings.t('auth.showPassword')
                    : strings.t('auth.hidePassword'),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) => value != null && value.length >= 6
                ? null
                : strings.t('auth.minPassword'),
          ),
          if (!signUp)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: auth.busy ? null : () => _showForgotPassword(auth),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: Text(strings.t('auth.forgot')),
              ),
            ),
          if (signUp) ...<Widget>[
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirm,
              obscureText: _obscureConfirm,
              autofillHints: const <String>[AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: strings.t('auth.confirmPassword'),
                prefixIcon: const Icon(Icons.lock_reset_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirm
                      ? strings.t('auth.showPassword')
                      : strings.t('auth.hidePassword'),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                  icon: Icon(
                    _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (value) =>
                  value == _password.text ? null : strings.t('auth.passwordMismatch'),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: auth.busy ? null : () => _submit(auth),
            child: auth.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(signUp ? strings.t('auth.createAccount') : strings.t('auth.signIn')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: auth.busy ? null : auth.signInAnonymously,
            icon: const NoorIcon(NoorGlyph.noor, size: 18),
            label: Text(strings.t('auth.continueAnonymous')),
          ),
          if (auth.error != null) ...<Widget>[
            const SizedBox(height: 16),
            _MessageBox(
              icon: Icons.error_outline_rounded,
              color: theme.colorScheme.error,
              child: Text(auth.error!, style: theme.textTheme.bodySmall),
            ),
          ],
          if (auth.notice != null) ...<Widget>[
            const SizedBox(height: 16),
            _MessageBox(
              icon: Icons.mark_email_unread_outlined,
              color: noor.goldInk,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(auth.notice!, style: theme.textTheme.bodySmall),
                  if (auth.pendingEmail != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: auth.busy ? null : auth.resendVerification,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(strings.t('auth.resendEmail')),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (auth.isDemo) ...<Widget>[
            const SizedBox(height: 18),
            _MessageBox(
              icon: Icons.wifi_off_rounded,
              color: theme.colorScheme.onSurfaceVariant,
              child: Text(
                strings.t('auth.demoNotice'),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final _AuthMode mode;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    final strings = context.strings;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: noor.isDark ? 0.35 : 0.6),
        border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ModeButton(
              label: strings.t('auth.signIn'),
              selected: mode == _AuthMode.signIn,
              onTap: () => onChanged(_AuthMode.signIn),
            ),
          ),
          Expanded(
            child: _ModeButton(
              label: strings.t('auth.createAccount'),
              selected: mode == _AuthMode.signUp,
              onTap: () => onChanged(_AuthMode.signUp),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadii.pill),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NoorRadii.pill),
            gradient: selected
                ? LinearGradient(colors: <Color>[
                    theme.colorScheme.primaryContainer,
                    noor.gold.withValues(alpha: noor.isDark ? 0.24 : 0.28),
                  ])
                : null,
            border: Border.all(
              color: selected ? noor.gold.withValues(alpha: 0.5) : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected
                  ? (noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep)
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.icon, required this.color, required this.child});

  final IconData icon;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.small),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return AlertDialog(
      title: Text(strings.t('auth.resetTitle')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(strings.t('auth.resetBody')),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              decoration: InputDecoration(labelText: strings.t('auth.email')),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_email.text.trim()),
          child: Text(strings.t('auth.sendLink')),
        ),
      ],
    );
  }
}

class _AuthHero extends StatelessWidget {
  const _AuthHero({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final titleColor = noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep;
    return ClipRRect(
      borderRadius: BorderRadius.circular(NoorRadii.large),
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 196 : 0),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: noor.heroGradient,
          ),
          border: Border.all(color: noor.gold.withValues(alpha: 0.25)),
          borderRadius: BorderRadius.circular(NoorRadii.large),
        ),
        child: PatternBackdrop(
          arabesque: true,
          child: Stack(
            children: <Widget>[
              Positioned(
                right: -18,
                bottom: -20,
                child: NoorIcon(
                  NoorGlyph.dome,
                  size: compact ? 130 : 190,
                  color: noor.gold.withValues(alpha: 0.14),
                  strokeWidth: 1.1,
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 22 : 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                  mainAxisAlignment: compact ? MainAxisAlignment.start : MainAxisAlignment.center,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        NoorLogoMark(size: compact ? 46 : 58),
                        const SizedBox(height: 10),
                        Text(
                          'Noor AI',
                          style: (compact ? theme.textTheme.headlineSmall : theme.textTheme.headlineMedium)
                              ?.copyWith(
                            fontFamily: NoorFonts.heading,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 12 : 26),
                    Text(
                      'A calm space for reading, recitation and memorisation.',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 20),
                    GoldRule(width: compact ? 120 : 180),
                    if (!compact) ...<Widget>[
                      const SizedBox(height: 18),
                      Text(
                        'Verified Uthmani text · Saheeh International meanings · offline-first.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
