import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/l10n/noor_l10n.dart';
import '../../../core/l10n/profile_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/sources/auth_service.dart';
import '../../../state/auth_controller.dart';
import '../../widgets/noor_ornaments.dart';

/// Security settings for TOTP two-factor authentication.
///
/// Three states, all handled here:
///  * a password sign-in is waiting for its aal2 code ([AuthController.mfaPending]);
///  * no factor yet: enroll, show the QR/secret and confirm one code;
///  * an enabled factor: show the state and disable it after a code check.
class MfaScreen extends StatefulWidget {
  const MfaScreen({super.key});

  @override
  State<MfaScreen> createState() => _MfaScreenState();
}

class _MfaScreenState extends State<MfaScreen> {
  final TextEditingController _code = TextEditingController();
  final TextEditingController _challengeCode = TextEditingController();

  List<MfaFactor> _factors = const <MfaFactor>[];
  MfaEnrollment? _enrollment;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _challengeCode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthController>();
    if (!auth.mfaSupported) {
      setState(() => _loading = false);
      return;
    }
    try {
      final factors = await auth.mfaFactors();
      if (!mounted) return;
      setState(() {
        _factors = factors;
        _loading = false;
        _loadError = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _startEnrollment() async {
    final auth = context.read<AuthController>();
    final enrollment = await auth.enrollTotp();
    if (!mounted || enrollment == null) return;
    setState(() => _enrollment = enrollment);
  }

  Future<void> _confirmEnrollment() async {
    final auth = context.read<AuthController>();
    final enrollment = _enrollment;
    final strings = context.strings;
    if (enrollment == null) return;
    final ok = await auth.confirmTotpEnrollment(
      factorId: enrollment.factorId,
      code: _code.text,
    );
    if (!mounted) return;
    if (ok) {
      _code.clear();
      setState(() => _enrollment = null);
      await _load();
      if (mounted) _snack(strings.profile('profile.mfaVerified'));
    }
  }

  Future<void> _verifyChallenge() async {
    final auth = context.read<AuthController>();
    final strings = context.strings;
    final ok = await auth.verifyMfaCode(_challengeCode.text);
    if (!mounted) return;
    if (ok) {
      _challengeCode.clear();
      _snack(strings.profile('profile.mfaVerified'));
      await _load();
    }
  }

  Future<void> _disable(MfaFactor factor) async {
    final auth = context.read<AuthController>();
    final strings = context.strings;
    final code = await showDialog<String>(
      context: context,
      builder: (_) => _MfaCodeDialog(
        title: strings.profile('profile.mfaDisableTitle'),
        body: strings.profile('profile.mfaDisableBody'),
        action: strings.profile('profile.mfaDisable'),
      ),
    );
    if (code == null || code.isEmpty) return;
    final ok = await auth.disableMfa(factorId: factor.id, code: code);
    if (!mounted) return;
    if (ok) {
      await _load();
      if (mounted) _snack(strings.profile('profile.mfaDisabled'));
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final strings = context.strings;
    final theme = Theme.of(context);
    final verified = _factors.where((factor) => factor.verified).toList(growable: false);
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile('profile.mfaTitle'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (auth.mfaPending) ...<Widget>[
              _buildPendingChallenge(context, auth, strings),
              const SizedBox(height: 22),
            ],
            if (!auth.mfaSupported)
              SoftCard(child: Text(strings.profile('profile.mfaUnavailable')))
            else if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_enrollment != null)
              _buildEnrollment(context, auth, strings, _enrollment!)
            else if (verified.isNotEmpty)
              _buildEnabled(context, auth, strings, verified.first)
            else
              _buildEnable(context, auth, strings),
            if (_loadError != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(_loadError!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (auth.error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(auth.error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPendingChallenge(
    BuildContext context,
    AuthController auth,
    NoorStrings strings,
  ) {
    final theme = Theme.of(context);
    return SoftCard(
      borderColor: theme.colorScheme.primary.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SectionHeader(
            title: strings.profile('profile.mfaPendingTitle'),
            subtitle: strings.profile('profile.mfaPendingBody'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _challengeCode,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              labelText: strings.profile('profile.mfaCode'),
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: auth.busy ? null : _verifyChallenge,
              child: Text(strings.profile('profile.mfaVerify')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnable(BuildContext context, AuthController auth, NoorStrings strings) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.shield_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.profile('profile.twoFactor'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(strings.profile('profile.mfaEnableBody')),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: auth.busy ? null : _startEnrollment,
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: Text(strings.profile('profile.mfaEnable')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnrollment(
    BuildContext context,
    AuthController auth,
    NoorStrings strings,
    MfaEnrollment enrollment,
  ) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(strings.profile('profile.mfaScan')),
          const SizedBox(height: 16),
          // QR codes always need a light background, in both themes.
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(NoorRadii.small),
              ),
              child: QrImageView(
                data: enrollment.uri,
                size: 180,
                backgroundColor: Colors.white,
                semanticsLabel: strings.profile('profile.mfaScan'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            strings.profile('profile.mfaSecret'),
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(NoorRadii.small),
                    color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.5),
                    ),
                  ),
                  child: SelectableText(
                    enrollment.secret,
                    style: const TextStyle(fontFamily: 'monospace', letterSpacing: 1.2),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: strings.profile('profile.mfaCopySecret'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: enrollment.secret));
                  if (context.mounted) _snack(strings.profile('profile.mfaSecretCopied'));
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              labelText: strings.profile('profile.mfaCode'),
              prefixIcon: const Icon(Icons.pin_outlined),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: auth.busy ? null : _confirmEnrollment,
              child: Text(strings.profile('profile.mfaConfirm')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnabled(
    BuildContext context,
    AuthController auth,
    NoorStrings strings,
    MfaFactor factor,
  ) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.verified_user_outlined, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.profile('profile.mfaEnabled'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              NoorBadge(
                label: strings.profile('profile.mfaEnabledBadge'),
                glyph: NoorGlyph.star8,
                tint: NoorTheme.of(context).goldInk,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(strings.profile('profile.mfaEnabledBody')),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              onPressed: auth.busy ? null : () => _disable(factor),
              icon: const Icon(Icons.remove_circle_outline, size: 18),
              label: Text(strings.profile('profile.mfaDisable')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for a 6-digit code before a sensitive action (disabling 2FA).
class _MfaCodeDialog extends StatefulWidget {
  const _MfaCodeDialog({
    required this.title,
    required this.body,
    required this.action,
  });

  final String title;
  final String body;
  final String action;

  @override
  State<_MfaCodeDialog> createState() => _MfaCodeDialogState();
}

class _MfaCodeDialogState extends State<_MfaCodeDialog> {
  final TextEditingController _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.body),
          const SizedBox(height: 14),
          TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(labelText: strings.profile('profile.mfaCode')),
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_code.text),
          child: Text(widget.action),
        ),
      ],
    );
  }
}
