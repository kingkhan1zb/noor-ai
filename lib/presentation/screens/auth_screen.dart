import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../state/auth_controller.dart';
import '../widgets/noor_ornaments.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;
    if (_register) {
      await auth.register(_email.text.trim(), _password.text);
    } else {
      await auth.signIn(_email.text.trim(), _password.text);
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
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(flex: 5, child: const _AuthHero(compact: false)),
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
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Sign in to keep your progress', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Your bookmarks, revisions and plans stay private to your account.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const <String>[AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
            validator: (value) => value != null && value.contains('@') ? null : 'Enter a valid email',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _password,
            obscureText: true,
            autofillHints: const <String>[AutofillHints.password],
            decoration: const InputDecoration(
              labelText: 'Password',
              prefixIcon: Icon(Icons.lock_outline_rounded),
            ),
            validator: (value) => value != null && value.length >= 6 ? null : 'Use at least 6 characters',
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: auth.busy ? null : () => _submit(auth),
            child: Text(_register ? 'Create account' : 'Sign in'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: auth.busy ? null : () => setState(() => _register = !_register),
            child: Text(_register ? 'I already have an account' : 'Create a study account'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: auth.busy ? null : auth.signInAnonymously,
            icon: const NoorIcon(NoorGlyph.noor, size: 18),
            label: const Text('Continue anonymously'),
          ),
          if (auth.error != null) ...<Widget>[
            const SizedBox(height: 16),
            Text(auth.error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: noor.gold.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(NoorRadii.medium),
              border: Border.all(color: noor.gold.withValues(alpha: 0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                NoorIcon(NoorGlyph.dome, size: 18, color: noor.goldInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No Firebase credentials bundled: without configuration the app opens directly in offline demo mode.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
