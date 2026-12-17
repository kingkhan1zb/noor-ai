import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/l10n/profile_strings.dart';
import '../../core/notifications/reminder_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../data/sources/backup_service.dart';
import '../../data/sources/cloud_backup_service.dart';
import '../../data/sources/preferences_store.dart';
import '../../state/auth_controller.dart';
import '../../state/locale_controller.dart';
import '../../state/media_controller.dart';
import '../../state/settings_controller.dart';
import '../../state/study_controller.dart';
import '../widgets/noor_ornaments.dart';
import 'about/about_screen.dart';
import 'about/feedback_screen.dart';
import 'about/privacy_screen.dart';
import 'community/dua_board_screen.dart';
import 'community/halaqah_list_screen.dart';
import 'kids/kids_home_screen.dart';
import 'security/family_screen.dart';
import 'security/mfa_screen.dart';

/// Account and study-profile hub: identity, password, language, reminders,
/// data export and sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name;
  final _linkFormKey = GlobalKey<FormState>();
  final _linkEmail = TextEditingController();
  final _linkPassword = TextEditingController();
  bool _linkPasswordVisible = false;
  bool _deleting = false;
  bool _backingUp = false;
  bool _restoringCloud = false;
  late bool _remindersEnabled;
  late int _reminderMinutes;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: context.read<SettingsController>().settings.displayName);
    final preferences = context.read<PreferencesStore>();
    _remindersEnabled = preferences.remindersEnabled;
    _reminderMinutes = preferences.reminderMinutes;
    KidsModeController.instance.addListener(_onKidsModeChanged);
    KidsModeController.instance.load();
    // Opportunistic automatic backup; CloudBackupService skips it when the
    // last one is younger than 24h or no Supabase session exists.
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoCloudBackup());
  }

  void _onKidsModeChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    KidsModeController.instance.removeListener(_onKidsModeChanged);
    _name.dispose();
    _linkEmail.dispose();
    _linkPassword.dispose();
    super.dispose();
  }

  Future<void> _changePassword(AuthController auth) async {
    final strings = context.strings;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.t('profile.passwordUpdated'))),
      );
    }
  }

  Future<void> _exportData() async {
    final study = context.read<StudyController>();
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await study.exportData();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _ExportDialog(json: json, data: data, strings: strings),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('${strings.t('profile.exportFailed')}: $error')),
      );
    }
  }

  Future<void> _linkAccount(AuthController auth) async {
    if (!(_linkFormKey.currentState?.validate() ?? false)) return;
    final strings = context.strings;
    final email = _linkEmail.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final linked = await auth.linkEmailPassword(email, _linkPassword.text);
    if (!mounted || !linked) return;
    _linkEmail.clear();
    _linkPassword.clear();
    setState(() => _linkPasswordVisible = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          strings.profile('profile.linkSent').replaceAll('{email}', email),
        ),
      ),
    );
  }

  Future<void> _deleteAccount(AuthController auth) async {
    final strings = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _DeleteAccountDialog(strings: strings),
    );
    if (confirmed != true) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _deleting = true);
    try {
      await Supabase.instance.client.functions.invoke('delete-account');
      await auth.signOut();
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.accountDeleted'))),
      );
    } on FunctionException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.status == 404
                ? strings.profile('profile.deleteNotDeployed')
                : '${strings.profile('profile.deleteFailed')}: '
                    '${error.details ?? error.reasonPhrase ?? error.status}',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('profile.deleteFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _restoreBackup() async {
    final study = context.read<StudyController>();
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final parsed = await showDialog<Map<String, List<Map<String, dynamic>>>>(
      context: context,
      builder: (_) => _RestoreDialog(strings: strings),
    );
    if (parsed == null) return;
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.profile('profile.restoreConfirmTitle')),
        content: Text(strings.profile('profile.restoreConfirmBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.profile('profile.restoreAction')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await study.importData(parsed);
      final error = study.error;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? strings.profile('profile.restoreDone')
                : '${strings.profile('profile.restoreFailed')}: $error',
          ),
        ),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('profile.restoreFailed')}: $error'),
        ),
      );
    }
  }

  Future<void> _autoCloudBackup() async {
    if (!mounted) return;
    final auth = context.read<AuthController>();
    if (!CloudBackupService.matchesCurrentUser(auth.user?.uid)) return;
    final study = context.read<StudyController>();
    final service = CloudBackupService.forCurrentSession(export: study.exportData);
    if (service == null) return;
    try {
      await service.autoBackupIfDue();
    } on Object {
      // Automatic backups are silent: the manual action surfaces errors.
    }
  }

  Future<void> _backUpNow() async {
    final study = context.read<StudyController>();
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final service = CloudBackupService.forCurrentSession(export: study.exportData);
    if (service == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.backupSignIn'))),
      );
      return;
    }
    setState(() => _backingUp = true);
    try {
      await service.backUpFromCurrentData();
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.backupDone'))),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('profile.backupFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _restoreCloudBackup() async {
    final study = context.read<StudyController>();
    final strings = context.strings;
    final messenger = ScaffoldMessenger.of(context);
    final service = CloudBackupService.forCurrentSession();
    if (service == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.backupSignIn'))),
      );
      return;
    }
    setState(() => _restoringCloud = true);
    try {
      final backups = await service.listBackups();
      if (!mounted) return;
      if (backups.isEmpty) {
        messenger.showSnackBar(
          SnackBar(content: Text(strings.profile('profile.backupEmpty'))),
        );
        return;
      }
      final selected = await showDialog<String>(
        context: context,
        builder: (_) => _CloudRestoreDialog(backups: backups, strings: strings),
      );
      if (selected == null || !mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.profile('profile.restoreConfirmTitle')),
          content: Text(strings.profile('profile.restoreConfirmBody')),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.profile('profile.restoreAction')),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final data = await service.download(selected);
      await study.importData(data);
      messenger.showSnackBar(
        SnackBar(content: Text(strings.profile('profile.backupRestored'))),
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${strings.profile('profile.restoreFailed')}: $error'),
        ),
      );
    } finally {
      if (mounted) setState(() => _restoringCloud = false);
    }
  }

  Future<void> _signOut(AuthController auth) async {
    final strings = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.t('profile.signOutQuestion')),
        content: Text(strings.t('profile.signOutBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.t('profile.signOut')),
          ),
        ],
      ),
    );
    if (confirmed == true) await auth.signOut();
  }

  Future<void> _toggleReminders(bool value) async {
    final strings = context.strings;
    final preferences = context.read<PreferencesStore>();
    final reminders = context.read<ReminderService>();
    final study = context.read<StudyController>();
    final messenger = ScaffoldMessenger.of(context);
    if (!value) {
      await preferences.setRemindersEnabled(false);
      await reminders.cancelAll();
      if (mounted) setState(() => _remindersEnabled = false);
      return;
    }
    final granted = await reminders.requestPermissions();
    if (!granted) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.t('profile.notificationsDenied'))),
      );
      return;
    }
    final time = TimeOfDay(hour: _reminderMinutes ~/ 60, minute: _reminderMinutes % 60);
    await preferences.setRemindersEnabled(true);
    await reminders.scheduleDailyReminder(time: time, dueCount: study.dueVerses().length);
    if (mounted) setState(() => _remindersEnabled = true);
  }

  Future<void> _pickReminderTime() async {
    final preferences = context.read<PreferencesStore>();
    final reminders = context.read<ReminderService>();
    final study = context.read<StudyController>();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminderMinutes ~/ 60, minute: _reminderMinutes % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await preferences.setReminderMinutes(minutes);
    if (preferences.remindersEnabled) {
      await reminders.scheduleDailyReminder(time: picked, dueCount: study.dueVerses().length);
    }
    if (mounted) setState(() => _reminderMinutes = minutes);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final settings = context.watch<SettingsController>();
    final media = context.watch<MediaController>();
    final locale = context.watch<LocaleController>();
    final strings = context.strings;
    final user = auth.user;
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final kidsMode = KidsModeController.instance.enabled;
    final email = user == null || user.email.isEmpty
        ? strings.t('profile.guestSession')
        : user.email;
    final reminderTime = TimeOfDay(hour: _reminderMinutes ~/ 60, minute: _reminderMinutes % 60);
    return Scaffold(
      appBar: AppBar(title: Text(strings.t('profile.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              child: Row(
                children: <Widget>[
                  _ProfileAvatar(url: media.avatarUrl),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          settings.settings.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(fontFamily: NoorFonts.heading),
                        ),
                        const SizedBox(height: 2),
                        Text(email, style: theme.textTheme.bodySmall),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: <Widget>[
                            if (auth.isDemo)
                              NoorBadge(
                                label: strings.t('profile.demoOffline'),
                                glyph: NoorGlyph.dome,
                              ),
                            if (user?.isAnonymous ?? false)
                              NoorBadge(
                                label: strings.t('profile.guest'),
                                glyph: NoorGlyph.crescent,
                              ),
                            if (user != null && !user.isDemo && !user.isAnonymous)
                              NoorBadge(
                                label: strings.t('profile.syncedAccount'),
                                glyph: NoorGlyph.star8,
                                tint: noor.goldInk,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!kidsMode && user?.isAnonymous == true && auth.canLinkAccount) ...<Widget>[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.profile('profile.secureProgress'),
                subtitle: strings.profile('profile.secureProgressBody'),
              ),
              const SizedBox(height: 10),
              SoftCard(
                child: Form(
                  key: _linkFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      TextFormField(
                        controller: _linkEmail,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.profile('profile.linkEmail'),
                          prefixIcon: const Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (value) {
                          final email = value?.trim() ?? '';
                          final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
                          return valid ? null : strings.t('auth.validEmail');
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _linkPassword,
                        obscureText: !_linkPasswordVisible,
                        decoration: InputDecoration(
                          labelText: strings.profile('profile.linkPassword'),
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _linkPasswordVisible = !_linkPasswordVisible,
                            ),
                            icon: Icon(
                              _linkPasswordVisible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (value) =>
                            (value?.length ?? 0) >= 6 ? null : strings.t('auth.minPassword'),
                      ),
                      if (auth.error != null) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          auth.error!,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.icon(
                          onPressed: auth.busy ? null : () => _linkAccount(auth),
                          icon: const Icon(Icons.mark_email_read_outlined, size: 18),
                          label: Text(strings.profile('profile.linkAccount')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.t('profile.studyProfile'),
              subtitle: strings.t('profile.studyProfileSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: _name,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: strings.t('profile.displayName'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    onSubmitted: settings.setDisplayName,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.tonal(
                      onPressed: () => settings.setDisplayName(_name.text),
                      child: Text(strings.t('profile.saveName')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.t('profile.language'),
              subtitle: strings.t('profile.languageSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: DropdownButtonFormField<AppLanguage>(
                initialValue: locale.language,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: strings.t('profile.language'),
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
              title: strings.profile('kids.title'),
              subtitle: strings.profile('kids.subtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    secondary: const Icon(Icons.child_care_rounded),
                    title: Text(strings.profile('kids.title')),
                    subtitle: Text(strings.profile('kids.subtitle')),
                    value: kidsMode,
                    onChanged: (value) => KidsModeController.instance.setEnabled(value),
                  ),
                  if (kidsMode) ...<Widget>[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text(
                            strings.profile('kids.greeting'),
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            strings.profile('kids.onBody'),
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => KidsModeController.instance.setEnabled(false),
                            icon: const Icon(Icons.exit_to_app_rounded, size: 18),
                            label: Text(strings.profile('kids.exit')),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (!kIsWeb) ...<Widget>[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.t('profile.reminders'),
                subtitle: strings.t('profile.remindersSubtitle'),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_active_outlined),
                      title: Text(strings.t('profile.reminders')),
                      value: _remindersEnabled,
                      onChanged: _toggleReminders,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.schedule_rounded),
                      title: Text(strings.t('profile.reminderTime')),
                      trailing: Text(
                        reminderTime.format(context),
                        style: theme.textTheme.titleSmall,
                      ),
                      onTap: _remindersEnabled ? _pickReminderTime : null,
                    ),
                  ],
                ),
              ),
            ],
            if (!kidsMode) ...<Widget>[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.t('profile.security'),
                subtitle: strings.t('profile.securitySubtitle'),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: <Widget>[
                    ListTile(
                      leading: const Icon(Icons.lock_outline_rounded),
                      title: Text(strings.t('profile.changePassword')),
                      subtitle: Text(strings.t('profile.changePasswordSubtitle')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: auth.busy ? null : () => _changePassword(auth),
                    ),
                    if (user != null && !auth.isDemo) ...<Widget>[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.shield_outlined),
                        title: Text(strings.profile('profile.twoFactor')),
                        subtitle: Text(
                          strings.profile(
                            auth.mfaEnabled
                                ? 'profile.mfaEnabled'
                                : 'profile.twoFactorSubtitle',
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const MfaScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.family_restroom_rounded),
                        title: Text(strings.profile('profile.family')),
                        subtitle: Text(strings.profile('profile.familySubtitle')),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const FamilyScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.assignment_outlined),
                        title: Text(strings.profile('profile.assignments')),
                        subtitle: Text(strings.profile('profile.assignmentsSubtitle')),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const AssignmentsScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: Icon(
                          Icons.delete_forever_rounded,
                          color: theme.colorScheme.error,
                        ),
                        title: Text(
                          strings.profile('profile.deleteAccount'),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                        subtitle: Text(strings.profile('profile.deleteAccountSubtitle')),
                        trailing: _deleting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: _deleting ? null : () => _deleteAccount(auth),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (!kidsMode && user != null && !auth.isDemo) ...<Widget>[
              const SizedBox(height: 22),
              SectionHeader(
                title: strings.profile('profile.halaqahSection'),
                subtitle: strings.profile('profile.halaqahSectionSubtitle'),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(strings.profile('profile.halaqah')),
                  subtitle: Text(strings.profile('profile.halaqahSubtitle')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const HalaqahListScreen()),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SoftCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.volunteer_activism_outlined),
                  title: Text(strings.t('dua.title')),
                  subtitle: Text(strings.t('dua.boardSubtitle')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const DuaBoardScreen()),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.t('profile.yourData'),
              subtitle: strings.t('profile.yourDataSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: Text(strings.t('profile.exportData')),
                    subtitle: Text(strings.t('profile.exportSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _exportData,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.restore_rounded),
                    title: Text(strings.profile('profile.restoreBackup')),
                    subtitle: Text(strings.profile('profile.restoreBackupSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _restoreBackup,
                  ),
                  if (!auth.isDemo) ...<Widget>[
                    const Divider(height: 1),
                    ListTile(
                      leading: _backingUp
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      title: Text(strings.profile('profile.backupNow')),
                      subtitle: Text(strings.profile('profile.backupNowSubtitle')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _backingUp ? null : _backUpNow,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: _restoringCloud
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_download_outlined),
                      title: Text(strings.profile('profile.backupRestore')),
                      subtitle: Text(strings.profile('profile.backupRestoreSubtitle')),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: _restoringCloud ? null : _restoreCloudBackup,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: strings.profile('about.section'),
              subtitle: strings.profile('about.sectionSubtitle'),
            ),
            const SizedBox(height: 10),
            SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.info_outline_rounded),
                    title: Text(strings.profile('about.title')),
                    subtitle: Text(
                      strings
                          .profile('about.version')
                          .replaceAll('{version}', AboutScreen.version),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(strings.profile('about.privacy')),
                    subtitle: Text(strings.profile('about.privacySubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.mark_email_read_outlined),
                    title: Text(strings.profile('about.feedback')),
                    subtitle: Text(strings.profile('about.feedbackSubtitle')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const FeedbackScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            OutlinedButton.icon(
              onPressed: auth.busy ? null : () => _signOut(auth),
              icon: const Icon(Icons.logout_rounded),
              label: Text(strings.t('profile.signOut')),
            ),
            if (auth.error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(auth.error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[theme.colorScheme.primaryContainer, noor.gold.withValues(alpha: 0.25)],
        ),
        border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
        image: url == null
            ? null
            : DecorationImage(image: NetworkImage(url!), fit: BoxFit.cover, onError: (_, _) {}),
      ),
      child: url == null
          ? Center(
              child: NoorIcon(
                NoorGlyph.beads,
                size: 26,
                color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
              ),
            )
          : null,
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate()) return;
    final updated = await auth.updatePassword(_password.text);
    if (updated && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final strings = context.strings;
    return AlertDialog(
      title: Text(strings.t('profile.changePassword')),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: strings.t('profile.newPassword')),
              validator: (value) =>
                  value != null && value.length >= 6 ? null : strings.t('auth.minPassword'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirm,
              obscureText: true,
              decoration: InputDecoration(labelText: strings.t('profile.confirmPassword')),
              validator: (value) =>
                  value == _password.text ? null : strings.t('auth.passwordMismatch'),
            ),
            if (auth.error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(auth.error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          onPressed: auth.busy ? null : () => _submit(auth),
          child: Text(strings.t('common.update')),
        ),
      ],
    );
  }
}

class _ExportDialog extends StatelessWidget {
  const _ExportDialog({required this.json, required this.data, required this.strings});

  final String json;
  final Map<String, List<Map<String, dynamic>>> data;
  final NoorStrings strings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = data.entries
        .where((entry) => entry.value.isNotEmpty)
        .map((entry) => '${entry.key}: ${entry.value.length}')
        .join(' · ');
    return AlertDialog(
      title: Text(strings.t('profile.yourDataTitle')),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              summary.isEmpty ? strings.t('profile.nothingStored') : summary,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 240),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(NoorRadii.small),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  json,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.t('common.close')),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final box = context.findRenderObject() as RenderBox?;
            try {
              await const BackupService().shareBackup(
                data,
                subject: strings.t('profile.yourDataTitle'),
                sharePositionOrigin: box == null
                    ? null
                    : box.localToGlobal(Offset.zero) & box.size,
              );
            } on Object catch (error) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text('${strings.profile('profile.shareFailed')}: $error'),
                ),
              );
            }
          },
          icon: const Icon(Icons.ios_share_rounded, size: 18),
          label: Text(strings.profile('profile.shareFile')),
        ),
        FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: json));
            if (!context.mounted) return;
            final messenger = ScaffoldMessenger.of(context);
            Navigator.of(context).pop();
            messenger.showSnackBar(
              SnackBar(content: Text(strings.t('profile.backupCopied'))),
            );
          },
          icon: const Icon(Icons.copy_rounded, size: 18),
          label: Text(strings.t('profile.copyJson')),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.strings});

  final NoorStrings strings;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _confirm = TextEditingController();
  bool _canDelete = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = widget.strings;
    return AlertDialog(
      title: Text(strings.profile('profile.deleteAccountTitle')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(strings.profile('profile.deleteAccountBody')),
          const SizedBox(height: 14),
          TextField(
            controller: _confirm,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: strings.profile('profile.deleteAccountConfirmHint'),
            ),
            onChanged: (value) => setState(
              () => _canDelete = value.trim() == 'DELETE',
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(strings.t('common.cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _canDelete ? () => Navigator.of(context).pop(true) : null,
          child: Text(strings.profile('profile.delete')),
        ),
      ],
    );
  }
}

class _CloudRestoreDialog extends StatelessWidget {
  const _CloudRestoreDialog({required this.backups, required this.strings});

  final List<CloudBackupInfo> backups;
  final NoorStrings strings;

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: Text(strings.profile('profile.backupRestoreTitle')),
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 8),
          child: Text(
            strings.profile('profile.backupRestoreBody'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        for (final backup in backups)
          ListTile(
            leading: Icon(
              backup.isLatest ? Icons.cloud_done_outlined : Icons.history_rounded,
            ),
            title: Text(
              backup.isLatest
                  ? '${backup.name} · ${strings.profile('profile.backupLatest')}'
                  : backup.name,
            ),
            subtitle: backup.updatedAt == null
                ? null
                : Text(backup.updatedAt!.toLocal().toString().split('.').first),
            onTap: () => Navigator.of(context).pop(backup.path),
          ),
      ],
    );
  }
}

class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog({required this.strings});

  final NoorStrings strings;

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  final _json = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _json.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final parsed = const BackupService().decode(_json.text);
      Navigator.of(context).pop(parsed);
    } on BackupFormatException catch (error) {
      setState(
        () => _error =
            '${widget.strings.profile('profile.restoreInvalid')}: ${error.message}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    return AlertDialog(
      title: Text(strings.profile('profile.restoreTitle')),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(strings.profile('profile.restoreBody')),
            const SizedBox(height: 12),
            TextField(
              controller: _json,
              minLines: 6,
              maxLines: 10,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: InputDecoration(
                hintText: strings.profile('profile.restoreHint'),
                border: const OutlineInputBorder(),
                errorText: _error,
                errorMaxLines: 4,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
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
          onPressed: _submit,
          child: Text(strings.profile('profile.restoreAction')),
        ),
      ],
    );
  }
}

