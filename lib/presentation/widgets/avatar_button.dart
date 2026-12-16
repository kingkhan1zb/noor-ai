import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/noor_l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/noor_icons.dart';
import '../../state/media_controller.dart';
import '../screens/profile_screen.dart';

class AvatarButton extends StatelessWidget {
  const AvatarButton({super.key});

  @override
  Widget build(BuildContext context) {
    final media = context.watch<MediaController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final url = media.avatarUrl;

    return IconButton(
      tooltip: 'Profile photo',
      onPressed: () => _openSheet(context),
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              theme.colorScheme.primaryContainer,
              noor.gold.withValues(alpha: 0.25),
            ],
          ),
          border: Border.all(color: noor.gold.withValues(alpha: 0.35)),
          image: url == null
              ? null
              : DecorationImage(
                  image: NetworkImage(url),
                  fit: BoxFit.cover,
                  onError: (_, _) {},
                ),
        ),
        child: url == null
            ? Center(
                child: NoorIcon(
                  NoorGlyph.beads,
                  size: 19,
                  color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                  strokeWidth: 1.5,
                ),
              )
            : null,
      ),
    );
  }

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const _AvatarSheet(),
    );
  }
}

class _AvatarSheet extends StatelessWidget {
  const _AvatarSheet();

  @override
  Widget build(BuildContext context) {
    final media = context.watch<MediaController>();
    final theme = Theme.of(context);
    final strings = context.strings;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_circle_outlined),
            title: Text(strings.t('profile.title')),
            subtitle: Text(strings.t('profile.avatarSubtitle')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              final navigator = Navigator.of(context);
              navigator.pop();
              navigator.push(
                MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Text(strings.t('profile.photoTitle'), style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(strings.t('profile.photoSubtitle'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(strings.t('profile.choosePhoto')),
            onTap: media.available && !media.busy ? media.uploadAvatar : null,
          ),
          if (media.avatarUrl != null)
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(strings.t('profile.removePhoto')),
              onTap: media.available && !media.busy ? media.removeAvatar : null,
            ),
          if (!media.available)
            Text(
              strings.t('profile.storageMissing'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          if (media.busy) const LinearProgressIndicator(),
          if (media.error != null)
            Text(media.error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
      ),
    );
  }
}
